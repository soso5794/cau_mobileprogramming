import 'dart:async';

import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/weather/calendar_weather_controller.dart';
import 'package:exercise_assist/weather/calendar_weather_panel.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';
import 'support/weather_fixture.dart';
import 'support/l10n_finders.dart';

final _day = DateTime.utc(2026, 12, 5);
final _place = WeatherPlace.choices.first;

WeatherForecast _history(
  WeatherPlace place, {
  DateTime? fetchedAt,
  int? missingHour,
}) {
  final json = weatherFixture(at: DateTime.utc(2026, 12, 4, 15), pastDays: 92);
  final hourly = json['hourly'] as Map<String, dynamic>;
  final count = (hourly['time'] as List).length;
  hourly['temperature_2m'] = List<Object?>.generate(count, (i) => i % 24 + 5.0);
  hourly['precipitation'] = List.generate(
    count,
    (i) => i % 24 == 19 ? 2.0 : 0.0,
  );
  hourly['precipitation_probability'] = List.generate(
    count,
    (i) => i % 24 == 19 ? 80 : 0,
  );
  hourly['weather_code'] = List.generate(count, (i) => i % 24 == 19 ? 61 : 0);
  if (missingHour != null) {
    (hourly['temperature_2m'] as List)[91 * 24 + missingHour] = null;
  }
  return WeatherForecast.fromJson(
    json,
    place: place,
    fetchedAt: fetchedAt ?? DateTime.now().toUtc(),
    pastDays: 92,
  );
}

class _Location implements LocationService {
  @override
  Future<GeoPoint> current() async => const GeoPoint(37.5, 126.9);
}

class _PendingWeather implements WeatherService {
  final requests = <(WeatherPlace, Completer<WeatherForecast>)>[];
  int closed = 0;
  @override
  Future<WeatherForecast> fetch(WeatherPlace place) {
    final pending = Completer<WeatherForecast>();
    requests.add((place, pending));
    return pending.future;
  }

  @override
  void close() => closed++;
}

void main() {
  test(
    'a fresh calendar cache expires at KST midnight, even after reopening',
    () async {
      var now = DateTime.utc(2026, 12, 5, 14, 59);
      final normal = _PendingWeather(), calendar = _PendingWeather();
      final app = AppState(
        weatherService: normal,
        calendarWeatherService: calendar,
        weatherClock: () => now,
      );
      addTearDown(app.dispose);
      final n = app.forecastForPlace(_place);
      final c = app.calendarForecastForPlace(_place);
      normal.requests.single.$2.complete(_history(_place, fetchedAt: now));
      calendar.requests.single.$2.complete(_history(_place, fetchedAt: now));
      await Future.wait([n, c]);
      now = now.add(const Duration(minutes: 2)); // 00:01 KST, same UTC date.
      final afterMidnight = app.calendarForecastForPlace(_place);
      expect(calendar.requests, hasLength(2));
      calendar.requests.last.$2.complete(_history(_place, fetchedAt: now));
      await afterMidnight;
      await app.forecastForPlace(_place);
      expect(normal.requests, hasLength(1));
    },
  );
  test('production services isolate the calendar 92-day setting', () {
    final app = AppState();
    expect((app.weatherService as OpenMeteoWeatherService).pastDays, 0);
    expect(
      (app.calendarWeatherService as OpenMeteoWeatherService).pastDays,
      92,
    );
    app.dispose();
  });

  test(
    'coordinate caches deduplicate independently and expire after 15 minutes',
    () async {
      final normal = _PendingWeather(), calendar = _PendingWeather();
      final app = makeApp(
        weatherService: normal,
        calendarWeatherService: calendar,
      );
      addTearDown(app.dispose);
      final n = app.forecastForPlace(_place);
      final c = app.calendarForecastForPlace(_place);
      expect(identical(c, app.calendarForecastForPlace(_place)), isTrue);
      expect(normal.requests, hasLength(1));
      expect(calendar.requests, hasLength(1));
      normal.requests.single.$2.complete(_history(_place));
      calendar.requests.single.$2.complete(
        _history(
          _place,
          fetchedAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 14),
          ),
        ),
      );
      await Future.wait([n, c]);
      await app.calendarForecastForPlace(
        WeatherPlace('same coordinate', _place.latitude, _place.longitude),
      );
      expect(calendar.requests, hasLength(1));
      final refreshed = app.calendarForecastForPlace(_place, refresh: true);
      calendar.requests.last.$2.complete(
        _history(
          _place,
          fetchedAt: DateTime.now().toUtc().subtract(
            const Duration(minutes: 16),
          ),
        ),
      );
      await refreshed;
      final expired = app.calendarForecastForPlace(_place);
      expect(calendar.requests, hasLength(3));
      calendar.requests.last.$2.complete(_history(_place));
      await expired;
      await app.forecastForPlace(_place);
      expect(normal.requests, hasLength(1));
    },
  );

  test(
    'failed requests retry, and late refresh cannot remove or replace a newer request',
    () async {
      final service = _PendingWeather();
      final app = makeApp(
        weatherService: service,
        calendarWeatherService: service,
      );
      final failed = app.calendarForecastForPlace(_place);
      final assertion = expectLater(failed, throwsA(isA<WeatherFailure>()));
      service.requests.single.$2.completeError(const WeatherFailure('offline'));
      await assertion;
      final older = app.calendarForecastForPlace(_place);
      final newer = app.calendarForecastForPlace(_place, refresh: true);
      final oldData = _history(_place), newData = _history(_place);
      service.requests[1].$2.complete(oldData);
      await older;
      expect(identical(app.calendarForecastForPlace(_place), newer), isTrue);
      service.requests[2].$2.complete(newData);
      await newer;
      expect(
        identical(await app.calendarForecastForPlace(_place), newData),
        isTrue,
      );
      final slow = app.calendarForecastForPlace(_place, refresh: true);
      final fast = app.calendarForecastForPlace(_place, refresh: true);
      final newestData = _history(_place);
      service.requests[4].$2.complete(newestData);
      await fast;
      service.requests[3].$2.complete(oldData);
      await slow;
      expect(
        identical(await app.calendarForecastForPlace(_place), newestData),
        isTrue,
      );
      app.dispose();
      expect(service.closed, 1);
    },
  );

  test(
    'yesterday, day 92, day 93, hours and KST midnight use the same archive',
    () async {
      var now = _day.add(const Duration(hours: 23, minutes: 59));
      final refreshes = <bool>[];
      final controller = CalendarWeatherController(
        now: () => now,
        locationService: _Location(),
        loadForecast: (place, {required refresh}) async {
          refreshes.add(refresh);
          return _history(
            place,
            fetchedAt: now.subtract(const Duration(hours: 9)),
          );
        },
      );
      addTearDown(controller.dispose);
      await controller.useCurrentLocation();
      final yesterday = _day.subtract(const Duration(days: 1));
      final oldest = _day.subtract(const Duration(days: 92));
      expect(controller.sample(yesterday)!.temperature, 23);
      expect(controller.sample(oldest), isNotNull);
      expect(controller.hoursOn(oldest), hasLength(24));
      expect(
        controller.sample(_day.subtract(const Duration(days: 93))),
        isNull,
      );
      expect(
        controller.isTooOld(_day.subtract(const Duration(days: 93))),
        isTrue,
      );
      expect(controller.sample(_day.add(const Duration(days: 6))), isNotNull);
      expect(controller.sample(_day.add(const Duration(days: 7))), isNull);
      controller.selectHour(19);
      controller.selectSport('농구');
      final sample = controller.sample(yesterday)!;
      expect(sample.code, 61);
      expect(
        ExerciseConditions.evaluate('농구', sample).score,
        lessThan(ExerciseConditions.evaluate('런닝', sample).score),
      );
      expect(controller.sample(yesterday, atHour: 18)!.temperature, 23);
      expect(refreshes, [false]);
      now = now.add(const Duration(minutes: 2));
      controller.refreshIfStale();
      await Future<void>.delayed(Duration.zero);
      expect(refreshes, [
        false,
        true,
      ], reason: 'Midnight must bypass even a fresh coordinate cache.');
      expect(controller.sample(oldest), isNull);
      expect(
        DateUtils.isSameDay(
          controller.oldestDay,
          oldest.add(const Duration(days: 1)),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'historical detail shows archived forecast, missing hour, other times and range notice',
    (tester) async {
      final controller = CalendarWeatherController(
        now: () => _day,
        locationService: _Location(),
        loadForecast: (p, {required refresh}) async =>
            _history(p, missingHour: 18),
      );
      addTearDown(controller.dispose);
      await controller.selectPlace(_place);
      var date = _day.subtract(const Duration(days: 1));
      Future<void> show() => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: controller,
                builder: (_, child) =>
                    CalendarWeatherPanel(controller: controller, date: date),
              ),
            ),
          ),
        ),
      );
      await show();
      expect(find.textContaining('과거 날씨 · 보관된 예보 자료'), findsOneWidget);
      expect(find.text('이 시간의 날씨 자료가 없어요'), findsOneWidget);
      expect(find.byKey(const Key('calendar-weather-score')), findsNothing);
      expect(find.byKey(const Key('calendar-weather-current')), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calendar-weather-hour-18')), findsNothing);
      await tap(tester, find.byKey(const Key('calendar-weather-hour-19')));
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-temperature')))
            .data,
        contains('24.0°C'),
      );
      expect(find.byKey(const Key('calendar-weather-score')), findsOneWidget);
      await tap(tester, find.text('운동지수 근거와 상세 정보'));
      expect(find.text('습도 50% · 시간당 강수 2.0mm'), findsOneWidget);
      date = _day.subtract(const Duration(days: 93));
      await show();
      expect(find.text('최근 92일까지만 조회할 수 있어요'), findsOneWidget);
      expect(
        find.byKey(const Key('calendar-weather-temperature')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'hour cards scroll horizontally, update detail without fetching and reveal selection on date changes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      var requests = 0;
      final controller = CalendarWeatherController(
        now: () => _day,
        locationService: _Location(),
        loadForecast: (p, {required refresh}) async {
          requests++;
          return _history(p);
        },
      );
      addTearDown(controller.dispose);
      await controller.selectPlace(_place);
      var date = _day;
      Future<void> show() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (_, child) =>
                      CalendarWeatherPanel(controller: controller, date: date),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final strip = find.byKey(const Key('calendar-weather-hours'));
      Finder card(int hour) => find.byKey(Key('calendar-weather-hour-$hour'));
      void expectVisible(int hour) {
        final bounds = tester.getRect(strip);
        final target = tester.getRect(card(hour));
        expect(target.left, greaterThanOrEqualTo(bounds.left));
        expect(target.right, lessThanOrEqualTo(bounds.right));
      }

      await show();
      await tester.ensureVisible(strip);
      await tester.pumpAndSettle();
      expectVisible(18);
      expect(find.text('습도 50% · 시간당 강수 0.0mm'), findsNothing);
      expect(
        find.descendant(of: card(19), matching: find.text('강수 80%')),
        findsOneWidget,
      );
      final oldScore = tester
          .widget<Text>(keyText(const Key('calendar-weather-score')))
          .data;
      final vertical = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final before = vertical.pixels;
      await tester.tap(card(19));
      await tester.pumpAndSettle();
      expect(controller.hour, 19);
      expect(
        vertical.pixels,
        before,
        reason: 'Selecting an hour must not move the page.',
      );
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-temperature')))
            .data,
        contains('24.0°C'),
      );
      expect(
        tester
            .widget<Text>(keyText(const Key('calendar-weather-score')))
            .data,
        isNot(oldScore),
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.selected == true &&
              (w.properties.label?.startsWith('19:00') ?? false),
        ),
        findsOneWidget,
      );

      // Browse away without selecting, then switch dates: return to hour 19.
      await tester.drag(strip, const Offset(900, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(card(19)).left,
        greaterThan(tester.getRect(strip).right),
      );
      date = _day.add(const Duration(days: 1));
      await show();
      expect(controller.hour, 19);
      expectVisible(19);

      // The start and end of the day remain reachable using horizontal swipes.
      await tester.drag(strip, const Offset(-4000, 0));
      await tester.pumpAndSettle();
      await tester.tap(card(23));
      await tester.pumpAndSettle();
      expect(controller.hour, 23);
      await tester.drag(strip, const Offset(4000, 0));
      await tester.pumpAndSettle();
      await tester.tap(card(0));
      await tester.pumpAndSettle();
      expect(controller.hour, 0);
      expect(requests, 1);
      date = _day.add(const Duration(days: 7));
      await show();
      expect(find.text('아직 예보가 없어요'), findsOneWidget);
      expect(strip, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'long archived label wraps at 320 pixels, 200% text and landscape',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final controller = CalendarWeatherController(
        now: () => _day,
        locationService: _Location(),
        loadForecast: (p, {required refresh}) async => _history(p),
      );
      addTearDown(controller.dispose);
      await controller.selectPlace(_place);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CalendarWeatherPanel(
                controller: controller,
                date: _day.subtract(const Duration(days: 92)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('calendar-weather-time')),
      );
      expect(tester.takeException(), isNull);
      final strip = find.byKey(const Key('calendar-weather-hours'));
      await tester.ensureVisible(strip);
      await tester.pumpAndSettle();
      final card = find.byKey(const Key('calendar-weather-hour-18'));
      final portraitBounds = tester.getRect(strip);
      expect(
        tester.getRect(card).left,
        greaterThanOrEqualTo(portraitBounds.left),
      );
      expect(
        tester.getRect(card).right,
        lessThanOrEqualTo(portraitBounds.right),
      );
      expect(tester.getSize(card).height, greaterThan(160));
      tester.view.physicalSize = const Size(844, 320);
      await tester.pumpAndSettle();
      final landscapeBounds = tester.getRect(strip);
      expect(
        tester.getRect(card).left,
        greaterThanOrEqualTo(landscapeBounds.left),
      );
      expect(
        tester.getRect(card).right,
        lessThanOrEqualTo(landscapeBounds.right),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
