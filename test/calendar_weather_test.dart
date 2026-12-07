import 'dart:async';

import 'package:exercise_assist/calendar/workout_event.dart';
import 'package:exercise_assist/features/ai_workout_planner.dart';
import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:exercise_assist/weather/calendar_weather_controller.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/main.dart';
import 'package:exercise_assist/weather/weather_region_search_field.dart';
import 'package:exercise_assist/weather/weather_region_search.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart';
import 'support/weather_fixture.dart';
import 'support/l10n_finders.dart';

class _Location implements LocationService {
  Future<GeoPoint>? pending;
  int calls = 0;
  bool denied = false;
  @override
  Future<GeoPoint> current() async {
    calls++;
    if (denied) throw const LocationFailure('위치 권한이 거부되었어요.');
    return pending ?? const GeoPoint(37.5, 126.9);
  }
}

WeatherForecast _forecast(
  WeatherPlace place,
  DateTime kstDay, {
  int pastDays = 0,
}) {
  final fixture = weatherFixture(
    at: DateTime.utc(kstDay.year, kstDay.month, kstDay.day, -9),
    pastDays: pastDays,
  );
  final count = (pastDays + 7) * 24;
  final hourly = fixture['hourly'] as Map<String, dynamic>;
  hourly['temperature_2m'] = List.generate(count, (i) => (i % 24) + 5.0);
  hourly['precipitation'] = List.generate(
    count,
    (i) => i % 24 == 19 ? 2.0 : 0.0,
  );
  hourly['precipitation_probability'] = List.generate(
    count,
    (i) => i % 24 == 19 ? 80 : 0,
  );
  hourly['weather_code'] = List.generate(count, (i) => i % 24 == 19 ? 61 : 0);
  return WeatherForecast.fromJson(
    fixture,
    place: place,
    fetchedAt: DateTime.now().toUtc(),
    pastDays: pastDays,
  );
}

class _Weather implements WeatherService {
  final requests = <WeatherPlace>[];
  bool fail = false;
  @override
  Future<WeatherForecast> fetch(WeatherPlace place) async {
    requests.add(place);
    if (fail) throw const WeatherFailure('날씨 서버에 연결하지 못했어요.');
    return _forecast(place, koreaNow(), pastDays: 92);
  }

  @override
  void close() {}
}

class _RegionSearch extends WeatherRegionSearch {
  final calls = <(String, Completer<List<WeatherPlace>>)>[];
  @override
  Future<List<WeatherPlace>> search(String query) {
    final result = Completer<List<WeatherPlace>>();
    calls.add((query, result));
    return result.future;
  }
}

Finder get _calendarScroll => find
    .descendant(
      of: find.byKey(const PageStorageKey('profile-calendar-scroll')),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _showCalendar(
  WidgetTester tester,
  AppState app, {
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  await tester.runAsync(() => WeatherRegionSearch().search('서울'));
  await app.members.initialize();
  await app.members.useDemo('demo-basketball');
  await openApp(
    tester,
    app,
    location: '/me?tab=calendar',
    size: size,
    scale: scale,
  );
}

Future<void> _see(
  WidgetTester tester,
  Finder target, {
  double delta = 200,
}) async {
  await tester.scrollUntilVisible(target, delta, scrollable: _calendarScroll);
  await tester.pumpAndSettle();
}

Future<void> _expandWeather(WidgetTester tester) async {
  if (find.byKey(const Key('weather-region-query')).evaluate().isNotEmpty) {
    return;
  }
  final toggle = find.byKey(const Key('calendar-weather-toggle-label'));
  await _see(tester, toggle);
  await tester.tap(toggle);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _searchRegion(WidgetTester tester, String query) async {
  await _expandWeather(tester);
  final field = find.byKey(const Key('weather-region-query'));
  await _see(tester, field);
  await tester.enterText(field, query);
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('weekly planner saves only selected recommendations', (tester) async {
    final app = makeApp(weatherService: _Weather());
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    final owner = app.members.profile!;
    final originalIds = owner.events.map((event) => event.id).toSet();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AiWorkoutPlannerCard()),
          ),
        ),
      ),
    );
    await keyTap(tester, 'weekly-plan-generate');
    final choices = find.byWidgetPredicate((widget) =>
        widget is Semantics && widget.key is ValueKey<String> &&
        (widget.key as ValueKey<String>).value.startsWith('weekly-plan-select-'));
    final keys = tester.widgetList<Semantics>(choices)
        .map((card) => card.key!).toList();
    expect(keys.length, greaterThanOrEqualTo(3));
    Color? cardColor(Key key) => tester.widget<Material>(
      find.descendant(of: find.byKey(key), matching: find.byType(Material)).first,
    ).color;
    final idleColor = cardColor(keys.first);
    expect(idleColor, isNot(AppTheme.selectionLime));
    for (final key in keys) {
      expect(find.descendant(of: find.byKey(key), matching: find.byType(Checkbox)), findsNothing);
    }
    final save = find.byKey(const Key('weekly-plan-save-selected'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await keyTap(tester, 'weekly-plan-select-all');
    expect(tester.widgetList<Semantics>(choices).every((card) => card.properties.selected == true), isTrue);
    await keyTap(tester, 'weekly-plan-select-all');
    expect(tester.widgetList<Semantics>(choices).every((card) => card.properties.selected == false), isTrue);
    final chosen = [keys.first, keys.last];
    for (final key in chosen) {
      await tap(tester, find.byKey(key));
    }
    for (final key in chosen) {
      expect(cardColor(key), AppTheme.selectionLime);
    }
    for (final key in keys.where((key) => !chosen.contains(key))) {
      expect(cardColor(key), idleColor);
    }
    await tap(tester, find.byKey(chosen.first));
    expect(cardColor(chosen.first), idleColor);
    await tap(tester, find.byKey(chosen.first));
    expect(cardColor(chosen.first), AppTheme.selectionLime);
    expect(find.text('선택한 2개 일정을 캘린더에 저장'), findsOneWidget);
    await tap(tester, save);
    final savedIds = app.members.profile!.events
        .map((event) => event.id).toSet().difference(originalIds);
    expect(savedIds, chosen.map((key) =>
        (key as ValueKey<String>).value.substring('weekly-plan-select-'.length)).toSet());
    expect(choices, findsNWidgets(keys.length - 2));
    expect(tester.widgetList<Semantics>(choices).every((card) => card.properties.selected == false), isTrue);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });

  testWidgets('selected schedule precedes weather; details expand inline', (
    tester,
  ) async {
    final weather = _Weather(), location = _Location();
    final app = makeApp(weatherService: weather, locationService: location);
    await _showCalendar(tester, app);
    final today = koreaNow();
    await app.members.saveEvent(
      WorkoutEvent(
        id: 'weather-plan-calendar-weather-order',
        title: '날씨보다 먼저 표시되는 일정',
        sport: '농구',
        start: DateTime(today.year, today.month, today.day, 18),
        minutes: 60,
        notes: '실제 7일 예보 · 18:00 KST · 운동 환경지수 12점',
      ),
      ownerId: app.members.profile!.id,
    );
    await tester.pumpAndSettle();
    final summary = find.byKey(const Key('calendar-weather-summary'));
    final event = find.text('날씨보다 먼저 표시되는 일정');
    final field = find.byKey(const Key('weather-region-query'));
    final schedule = find.byKey(const Key('calendar-schedule-summary'));
    final scheduleToggle = find.byKey(const Key('calendar-schedule-toggle-label'));
    final planner = find.byKey(const Key('calendar-ai-weekly-plan'));
    final add = find.byKey(const Key('calendar-add'));
    expect(schedule, findsOneWidget);
    expect(summary, findsOneWidget);
    expect(event, findsNothing);
    expect(planner, findsNothing);
    expect(add, findsNothing);
    expect(field, findsNothing);
    await _see(tester, scheduleToggle);
    await tester.tap(scheduleToggle);
    await tester.pumpAndSettle();
    expect(event, findsOneWidget);
    expect(
      find.text('실제 일주일간 예보 · 18:00 KST · 운동 환경지수 12점'),
      findsOneWidget,
    );
    expect(find.textContaining('실제 7일 예보 · '), findsNothing);
    expect(summary, findsOneWidget);
    expect(
      tester.getBottomLeft(event).dy,
      lessThan(tester.getTopLeft(summary).dy),
    );
    expect(field, findsNothing);
    final requests = weather.requests.length;
    await _expandWeather(tester);
    expect(field, findsOneWidget);
    for (final sport in ['농구', '런닝', '축구']) {
      expect(find.byKey(Key('calendar-weather-sport-$sport')), findsOneWidget);
    }
    final toggle = find.byKey(const Key('calendar-weather-toggle-label'));
    await _see(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(event, findsOneWidget);
    expect(weather.requests, hasLength(requests));
    expect(add, findsOneWidget);
    expect(find.descendant(of: schedule, matching: add), findsOneWidget);
    expect(tester.getBottomLeft(event).dy, lessThan(tester.getTopLeft(add).dy));
    expect(tester.getBottomLeft(add).dy, lessThan(tester.getTopLeft(planner).dy));
    expect(find.descendant(of: schedule, matching: event), findsOneWidget);
    expect(find.descendant(of: schedule, matching: planner), findsOneWidget);
    await _see(tester, scheduleToggle, delta: -200);
    await tester.tap(scheduleToggle);
    await tester.pumpAndSettle();
    expect(event, findsNothing);
    expect(planner, findsNothing);
    expect(add, findsNothing);
    expect(summary, findsOneWidget);
    await tester.tap(scheduleToggle);
    await tester.pumpAndSettle();
    expect(event, findsOneWidget);
    expect(planner, findsOneWidget);
    expect(add, findsOneWidget);
    expect(field, findsNothing);
    expect(weather.requests, hasLength(requests));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'past date cells show 18:00, day 92 opens detail and day 93 keeps schedules usable',
    (tester) async {
      final weather = _Weather();
      final app = makeApp(
        calendarWeatherService: weather,
        locationService: _Location(),
      );
      await _showCalendar(tester, app);
      final today = koreaNow();
      final oldest = DateTime(today.year, today.month, today.day - 92);
      final deltaMonths =
          (today.year - oldest.year) * 12 + today.month - oldest.month;
      for (var i = 0; i < deltaMonths; i++) {
        await _see(tester, find.byKey(const Key('calendar-prev')), delta: -300);
        await keyTap(tester, 'calendar-prev');
      }
      await _see(tester, find.byKey(Key('calendar-day-${oldest.day}')));
      await keyTap(tester, 'calendar-day-${oldest.day}');
      expect(
        tester
            .widget<Text>(
              keyText(Key('calendar-weather-temp-${oldest.day}')),
            )
            .data,
        '23°',
      );
      expect(
        find.byKey(Key('calendar-weather-icon-${oldest.day}')),
        findsOneWidget,
      );
      await _expandWeather(tester);
      await _see(tester, find.byKey(const Key('calendar-weather-time')));
      expect(find.textContaining('과거 날씨 · 보관된 예보 자료'), findsOneWidget);
      expect(find.byKey(const Key('calendar-weather-current')), findsNothing);
      await tap(tester, find.byKey(const Key('calendar-weather-hour-19')));
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-temperature')))
            .data,
        contains('24.0°C'),
      );
      final tooOld = oldest.subtract(const Duration(days: 1));
      await _see(tester, find.byKey(const Key('calendar-prev')), delta: -300);
      if (tooOld.month != oldest.month) await keyTap(tester, 'calendar-prev');
      await _see(tester, find.byKey(Key('calendar-day-${tooOld.day}')));
      await keyTap(tester, 'calendar-day-${tooOld.day}');
      expect(
        find.byKey(Key('calendar-weather-temp-${tooOld.day}')),
        findsNothing,
      );
      await _see(tester, find.text('최근 92일까지만 조회할 수 있어요'));
      await keyTap(tester, 'calendar-schedule-toggle-label');
      await keyTap(tester, 'calendar-add');
      await tester.enterText(find.byKey(const Key('event-title')), '과거 일정 기록');
      await keyTap(tester, 'event-save');
      expect(app.members.profile!.events.single.start.day, tooOld.day);
      expect(weather.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'GPS deadline recovers and disposal cancels an unfinished location request',
    (tester) async {
      final pending = Completer<GeoPoint>();
      final controller = CalendarWeatherController(
        loadForecast: (p, {required refresh}) => _Weather().fetch(p),
        locationService: _Location()..pending = pending.future,
      );
      final request = controller.useCurrentLocation();
      await tester.pump(const Duration(seconds: 15));
      await request;
      expect(controller.error, contains('시간이 초과'));
      expect(controller.loading, isFalse);
      final retried = controller.useCurrentLocation();
      controller.dispose();
      await retried;
      pending.completeError(Exception('late platform failure'));
      await tester.pump();
    },
  );

  test(
    'resuming after KST midnight or cache expiry refreshes the forecast',
    () async {
      var now = DateTime.utc(2026, 12, 5, 23, 59);
      var requests = 0;
      final controller = CalendarWeatherController(
        now: () => now,
        locationService: _Location(),
        loadForecast: (p, {required refresh}) async {
          requests++;
          final data = _forecast(p, now);
          return WeatherForecast(
            place: p,
            current: data.current,
            hours: data.hours,
            fetchedAt: now.subtract(const Duration(hours: 9)),
          );
        },
      );
      await controller.selectPlace(WeatherPlace.choices.first);
      controller.refreshIfStale();
      expect(requests, 1);
      now = now.add(const Duration(minutes: 2));
      controller.refreshIfStale();
      await Future<void>.delayed(Duration.zero);
      expect(requests, 2);
      expect(controller.sample(DateTime(2026, 12, 5)), isNull);
      expect(controller.sample(DateTime(2026, 12, 6)), isNotNull);
      now = now.add(const Duration(minutes: 16));
      controller.refreshIfStale();
      await Future<void>.delayed(Duration.zero);
      expect(requests, 3);
      controller.dispose();
    },
  );

  testWidgets('weather starts only when the profile calendar is opened', (
    tester,
  ) async {
    final weather = _Weather(), location = _Location();
    final app = makeApp(weatherService: weather, locationService: location);
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    final router = await openApp(tester, app, location: '/me');
    expect(weather.requests, isEmpty);
    expect(location.calls, 0);
    router.go('/me/weather');
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/me?tab=calendar',
    );
    expect(weather.requests, hasLength(1));
    expect(location.calls, 1);
    expect(weather.requests.single.name, '현재 위치');
    expect(weather.requests.single.latitude, 37.5);
    expect(find.byKey(const Key('calendar-weather-summary')), findsOneWidget);
    expect(find.byKey(const Key('weather-region-query')), findsNothing);
    await keyTap(tester, 'profile-tab-info');
    expect(router.routeInformationProvider.value.uri.toString(), '/me');
    router.go('/me/weather');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calendar-weather-summary')), findsOneWidget);
    expect(find.byKey(const Key('weather-region-query')), findsNothing);
  });

  test(
    'calendar uses KST, a seven-day horizon and a fixed 18:00 cell sample',
    () async {
      final place = WeatherPlace.choices.first;
      final day = DateTime.utc(2026, 12, 5, 14);
      var calls = 0;
      final controller = CalendarWeatherController(
        loadForecast: (p, {required refresh}) async {
          calls++;
          return _forecast(p, day);
        },
        locationService: _Location(),
        now: () => day,
      );
      await controller.selectPlace(place);
      expect(controller.sample(DateTime(2026, 12, 5))!.temperature, 23);
      expect(controller.sample(DateTime(2026, 12, 4)), isNull);
      expect(controller.sample(DateTime(2026, 12, 11)), isNotNull);
      expect(controller.sample(DateTime(2026, 12, 12)), isNull);
      expect(controller.hoursOn(DateTime(2026, 12, 5)), hasLength(24));
      controller.selectHour(19);
      controller.selectSport('농구');
      expect(controller.sample(DateTime(2026, 12, 5))!.code, 61);
      expect(controller.sample(DateTime(2026, 12, 5), atHour: 18)!.code, 0);
      expect(calls, 1);
      controller.dispose();
    },
  );

  test(
    'late forecast and GPS replies cannot replace a newly selected region',
    () async {
      final requests = <Completer<WeatherForecast>>[];
      final location = _Location();
      final gps = Completer<GeoPoint>();
      location.pending = gps.future;
      final controller = CalendarWeatherController(
        loadForecast: (p, {required refresh}) {
          final c = Completer<WeatherForecast>();
          requests.add(c);
          return c.future;
        },
        locationService: location,
      );
      final old = controller.selectPlace(WeatherPlace.choices[0]);
      final current = controller.selectPlace(WeatherPlace.choices[1]);
      requests[1].complete(_forecast(WeatherPlace.choices[1], koreaNow()));
      await current;
      requests[0].complete(_forecast(WeatherPlace.choices[0], koreaNow()));
      await old;
      expect(controller.place, WeatherPlace.choices[1]);
      final locating = controller.useCurrentLocation();
      final selected = controller.selectPlace(WeatherPlace.choices[2]);
      requests[2].complete(_forecast(WeatherPlace.choices[2], koreaNow()));
      await selected;
      gps.complete(const GeoPoint(0, 0));
      await locating;
      expect(controller.place, WeatherPlace.choices[2]);
      expect(requests, hasLength(3));
      controller.dispose();
    },
  );

  test(
    'refresh clears stale weather, handles failure, recovers and ignores disposed replies',
    () async {
      final weather = _Weather();
      var force = false;
      final controller = CalendarWeatherController(
        loadForecast: (p, {required refresh}) {
          force = refresh;
          return weather.fetch(p);
        },
        locationService: _Location(),
      );
      await controller.selectPlace(WeatherPlace.choices.first);
      weather.fail = true;
      final failed = controller.refresh();
      expect(controller.forecast, isNull);
      await failed;
      expect(force, isTrue);
      expect(controller.error, isNotNull);
      expect(controller.loading, isFalse);
      weather.fail = false;
      await controller.refresh();
      expect(controller.error, isNull);
      expect(controller.forecast, isNotNull);
      controller.dispose();
      final pending = Completer<WeatherForecast>();
      final disposed = CalendarWeatherController(
        loadForecast: (p, {required refresh}) => pending.future,
        locationService: _Location(),
      );
      final request = disposed.selectPlace(WeatherPlace.choices.first);
      disposed.dispose();
      pending.complete(_forecast(WeatherPlace.choices.first, koreaNow()));
      await request;
    },
  );

  test('GPS denial offers retry, while a chosen region needs no GPS', () async {
    final location = _Location()..denied = true;
    final weather = _Weather();
    final controller = CalendarWeatherController(
      loadForecast: (p, {required refresh}) => weather.fetch(p),
      locationService: location,
    );
    await controller.useCurrentLocation();
    expect(controller.error, contains('권한'));
    expect(controller.forecast, isNull);
    await controller.refresh();
    expect(location.calls, 2);
    await controller.selectPlace(WeatherPlace.choices.first);
    expect(controller.error, isNull);
    expect(location.calls, 2);
    controller.dispose();
  });

  testWidgets(
    'A flow plus B cells: day selection, hours, score and no extra requests',
    (tester) async {
      final weather = _Weather(), location = _Location();
      final app = makeApp(weatherService: weather, locationService: location);
      await _showCalendar(tester, app);
      final today = koreaNow();
      expect(weather.requests, hasLength(1));
      expect(location.calls, 1);
      expect(
        find.byKey(Key('calendar-weather-temp-${today.day}')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(keyText(Key('calendar-weather-temp-${today.day}')))
            .data,
        '23°',
      );
      expect(
        find.byKey(Key('calendar-weather-icon-${today.day}')),
        findsOneWidget,
      );
      await _expandWeather(tester);
      await _see(tester, find.byKey(const Key('calendar-weather-time')));
      expect(find.byKey(const Key('calendar-weather-current')), findsOneWidget);
      await tap(tester, find.byKey(const Key('calendar-weather-hour-19')));
      await _see(
        tester,
        find.byKey(const Key('calendar-weather-time')),
        delta: -250,
      );
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-time')))
            .data,
        contains('19:00'),
      );
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-temperature')))
            .data,
        contains('비'),
      );
      await tap(tester, find.byKey(const Key('calendar-weather-sport-런닝')));
      final score = tester
          .widget<Text>(keyText(const Key('calendar-weather-score')))
          .data;
      await tap(tester, find.byKey(const Key('calendar-weather-sport-농구')));
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-score')))
            .data,
        isNot(score),
      );
      await _see(
        tester,
        find.byKey(Key('calendar-day-${today.day}')),
        delta: -300,
      );
      expect(
        tester
            .widget<Text>(keyText(Key('calendar-weather-temp-${today.day}')))
            .data,
        '23°',
      );
      await keyTap(tester, 'calendar-next');
      await _see(tester, find.byKey(const Key('calendar-weather-unavailable')));
      expect(find.byKey(const Key('calendar-weather-current')), findsNothing);
      expect(weather.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'network failure keeps calendar CRUD usable, retry restores icons',
    (tester) async {
      final weather = _Weather()..fail = true;
      final app = makeApp(
        weatherService: weather,
        locationService: _Location(),
      );
      await _showCalendar(tester, app);
      await _expandWeather(tester);
      await _see(tester, find.byKey(const Key('calendar-weather-retry')));
      expect(find.text('날씨 서버에 연결하지 못했어요.'), findsOneWidget);
      final today = koreaNow();
      expect(
        find.byKey(Key('calendar-weather-temp-${today.day}')),
        findsNothing,
      );
      await keyTap(tester, 'calendar-schedule-toggle-label');
      await keyTap(tester, 'calendar-add');
      await tester.enterText(
        find.byKey(const Key('event-title')),
        '통신 실패 중에도 일정 저장',
      );
      await keyTap(tester, 'event-save');
      expect(app.members.profile!.events.single.title, '통신 실패 중에도 일정 저장');
      weather.fail = false;
      await _see(
        tester,
        find.byKey(const Key('calendar-weather-retry')),
        delta: -250,
      );
      await keyTap(tester, 'calendar-weather-retry');
      expect(
        find.byKey(Key('calendar-weather-temp-${today.day}')),
        findsOneWidget,
      );
      expect(weather.requests, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'region change updates calendar, preserves selected date and uses shared cache',
    (tester) async {
      final weather = _Weather();
      final location = _Location();
      final app = makeApp(weatherService: weather, locationService: location);
      await _showCalendar(tester, app);
      final tomorrow = koreaNow().add(const Duration(days: 1));
      if (tomorrow.month != koreaNow().month) {
        await keyTap(tester, 'calendar-next');
      }
      await keyTap(tester, 'calendar-day-${tomorrow.day}');
      await _searchRegion(tester, '흑석동');
      await tap(tester, find.byKey(const Key('weather-region-서울특별시 동작구 흑석동')));
      expect(weather.requests.last.name, '서울특별시 동작구 흑석동');
      expect(find.text('기준 지역 · 서울특별시 동작구 흑석동'), findsOneWidget);
      expect(
        find.text('${tomorrow.month}월 ${tomorrow.day}일 운동 날씨'),
        findsOneWidget,
      );
      final count = weather.requests.length;
      await app.calendarForecastForPlace(weather.requests.last);
      expect(weather.requests.length, count);
      await keyTap(tester, 'calendar-weather-gps');
      expect(location.calls, 2);
      expect(find.text('날씨 기준 지역 · 현재 위치'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'small, rotated and 200% text views preserve icons, long schedules and inline search',
    (tester) async {
      final weather = _Weather();
      final app = makeApp(
        weatherService: weather,
        locationService: _Location(),
      );
      await _showCalendar(tester, app, size: const Size(320, 844), scale: 2);
      final today = koreaNow();
      final owner = app.members.profile!.id;
      await app.members.saveEvent(
        WorkoutEvent(
          id: 'long-weather',
          title: '매우 긴 운동 일정 제목입니다 ' * 3,
          sport: '농구',
          start: DateTime(today.year, today.month, today.day, 18),
          minutes: 60,
          place: '중앙대학교 서울캠퍼스 아주 긴 장소 설명 ' * 3,
        ),
        ownerId: owner,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _expandWeather(tester);
      await _see(tester, find.byKey(const Key('weather-region-query')));
      tester.view.physicalSize = const Size(844, 390);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.byKey(const Key('weather-region-query')),
        '서',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('weather-region-query')))
            .controller!
            .text,
        '서',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      await keyTap(tester, 'calendar-schedule-toggle-label');
      await _see(tester, find.text('매우 긴 운동 일정 제목입니다 ' * 3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'region search rejects stale replies, handles failure and limits input',
    (tester) async {
      final search = _RegionSearch();
      WeatherPlace? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeatherRegionSearchField(
                search: search,
                onSelected: (place) => selected = place,
              ),
            ),
          ),
        ),
      );
      final field = find.byKey(const Key('weather-region-query'));
      await tester.enterText(field, '서울');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(field, '부산');
      await tester.pump(const Duration(milliseconds: 300));
      search.calls[1].$2.complete([WeatherPlace.choices[3]]);
      await tester.pumpAndSettle();
      search.calls[0].$2.complete([WeatherPlace.choices[0]]);
      await tester.pumpAndSettle();
      expect(find.text(WeatherPlace.choices[0].name), findsNothing);
      expect(find.text(WeatherPlace.choices[3].name), findsOneWidget);
      await tester.enterText(field, '없는지역');
      await tester.pump(const Duration(milliseconds: 300));
      search.calls[2].$2.completeError(Exception('asset unavailable'));
      await tester.pumpAndSettle();
      expect(find.text('지역 목록을 불러오지 못했어요. 다시 검색해주세요.'), findsOneWidget);
      await tester.enterText(field, '서울' * 80);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<TextField>(field).controller!.text.length, 80);
      search.calls[3].$2.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('검색 결과가 없어요. 시·구·동 이름을 확인해주세요.'), findsOneWidget);
      await tester.enterText(field, '서울');
      await tester.pump(const Duration(milliseconds: 300));
      search.calls[4].$2.complete([WeatherPlace.choices[0]]);
      await tester.pumpAndSettle();
      await tap(tester, find.text(WeatherPlace.choices[0].name));
      expect(selected, WeatherPlace.choices[0]);
      expect(
        tester.widget<TextField>(field).controller!.text,
        WeatherPlace.choices[0].name,
      );
      expect(
        find.byKey(ValueKey('weather-region-${WeatherPlace.choices[0].name}')),
        findsNothing,
      );
      await tester.enterText(field, '동작구');
      await tester.pump();
      await tester.enterText(field, '서');
      await tester.pump();
      search.calls[5].$2.complete([WeatherPlace.choices[0]]);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('weather-region-${WeatherPlace.choices[0].name}')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'GPS denial keeps inline search usable and selecting a result recovers',
    (tester) async {
      final location = _Location()..denied = true;
      final weather = _Weather();
      final app = makeApp(weatherService: weather, locationService: location);
      await _showCalendar(tester, app);
      expect(weather.requests, isEmpty);
      expect(location.calls, 1);
      await _expandWeather(tester);
      await _see(tester, find.byKey(const Key('calendar-weather-retry')));
      expect(find.text('위치 권한이 거부되었어요.'), findsOneWidget);
      await _searchRegion(tester, '흑석동');
      await tap(tester, find.byKey(const Key('weather-region-서울특별시 동작구 흑석동')));
      expect(weather.requests.single.name, '서울특별시 동작구 흑석동');
      expect(find.byKey(const Key('calendar-weather-retry')), findsNothing);
      expect(find.byKey(const Key('calendar-weather-score')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'search during startup GPS keeps the selected region when GPS finishes late',
    (tester) async {
      final gps = Completer<GeoPoint>();
      final location = _Location()..pending = gps.future;
      final weather = _Weather();
      final app = makeApp(weatherService: weather, locationService: location);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await tester.runAsync(() => WeatherRegionSearch().search('서울'));
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        app.dispose();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: const ExerciseAssistApp(initialLocation: '/me?tab=calendar'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _expandWeather(tester);
      final field = find.byKey(const Key('weather-region-query'));
      await tester.scrollUntilVisible(field, 200, scrollable: _calendarScroll);
      await tester.enterText(field, '흑석동');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      final result = find.byKey(const Key('weather-region-서울특별시 동작구 흑석동'));
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      gps.complete(const GeoPoint(0, 0));
      await tester.pumpAndSettle();
      expect(weather.requests, hasLength(1));
      expect(weather.requests.single.name, '서울특별시 동작구 흑석동');
      expect(find.text('날씨 기준 지역 · 서울특별시 동작구 흑석동'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
