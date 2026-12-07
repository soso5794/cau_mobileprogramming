import 'dart:async';

import 'package:exercise_assist/main.dart';
import 'package:exercise_assist/calendar/workout_calendar.dart';
import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/weather/live_weather_screen.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/weather/weather_region_search.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/weather_fixture.dart';

class TestLocationService implements LocationService {
  TestLocationService({this.pending, this.failure});
  Future<GeoPoint>? pending;
  LocationFailure? failure;
  int requests = 0;

  @override
  Future<GeoPoint> current() async {
    requests++;
    if (failure != null) throw failure!;
    return pending ?? const GeoPoint(37.5067, 126.9626);
  }
}

class ControlledWeatherService implements WeatherService {
  final requests = <(WeatherPlace, Completer<WeatherForecast>)>[];
  @override
  Future<WeatherForecast> fetch(WeatherPlace place) {
    final completer = Completer<WeatherForecast>();
    requests.add((place, completer));
    return completer.future;
  }

  void succeed(int i) => requests[i].$2.complete(
    WeatherForecast.fromJson(
      weatherFixture(),
      place: requests[i].$1,
      fetchedAt: DateTime.utc(2026, 11, 20, 3, 15),
    ),
  );
  @override
  void close() {}
}

class ControlledRegionSearch extends WeatherRegionSearch {
  final requests = <(String, Completer<List<WeatherPlace>>)>[];

  @override
  Future<List<WeatherPlace>> search(String query) {
    final completer = Completer<List<WeatherPlace>>();
    requests.add((query, completer));
    return completer.future;
  }
}

Future<void> showWeather(
  WidgetTester tester,
  ControlledWeatherService service, {
  double scale = 1,
  TestLocationService? location,
  WeatherRegionSearch? regionSearch,
}) async {
  final regions = regionSearch ?? WeatherRegionSearch();
  if (regionSearch == null) {
    await tester.runAsync(() => regions.search('서울'));
  }
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        brightness: scale > 1 ? Brightness.dark : Brightness.light,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: LiveWeatherScreen(
          service: service,
          locationService: location ?? TestLocationService(),
          regionSearch: regions,
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> searchRegion(
  WidgetTester tester,
  String query, {
  bool keyboard = false,
}) async {
  await tester.scrollUntilVisible(
    find.byKey(const Key('weather-region-query')),
    -120,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('live-weather-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.enterText(find.byKey(const Key('weather-region-query')), query);
  if (keyboard) {
    await tester.testTextInput.receiveAction(TextInputAction.search);
  } else {
    await tester.ensureVisible(find.byKey(const Key('weather-region-search')));
    await tester.tap(find.byKey(const Key('weather-region-search')));
  }
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('typing updates region suggestions without submitting', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    await showWeather(tester, service);
    service.succeed(0);
    await tester.pumpAndSettle();
    final query = find.byKey(const Key('weather-region-query'));
    final seoul = find.byKey(const Key('weather-region-서울특별시'));
    final dongjak = find.byKey(const Key('weather-region-서울특별시 동작구'));

    await tester.enterText(query, '서');
    await tester.pumpAndSettle();
    expect(find.text('지역명을 2자 이상 입력해주세요'), findsNothing);
    expect(seoul, findsNothing);
    await tester.enterText(query, '서울');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(seoul, findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(query, '동작구');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(seoul, findsNothing);
    expect(dongjak, findsOneWidget);
    expect(service.requests, hasLength(1));
    await tester.enterText(query, '');
    await tester.pumpAndSettle();
    expect(dongjak, findsNothing);
    expect(find.text('검색 결과가 없어요. 시·구·동 이름을 확인해주세요.'), findsNothing);
    expect(find.text('지역명을 2자 이상 입력해주세요'), findsNothing);

    await tester.enterText(query, '흑석동');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final result = find.byKey(const Key('weather-region-서울특별시 동작구 흑석동'));
    await tester.ensureVisible(result);
    await tester.tap(result);
    await tester.pump();
    expect(service.requests, hasLength(2));
    expect(service.requests.last.$1.name, '서울특별시 동작구 흑석동');
    expect(result, findsNothing);
    service.succeed(1);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('late suggestions ignore newer input, clearing and disposal', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    final regions = ControlledRegionSearch();
    await showWeather(tester, service, regionSearch: regions);
    service.succeed(0);
    await tester.pumpAndSettle();
    final query = find.byKey(const Key('weather-region-query'));
    const seoul = WeatherPlace('서울특별시', 37.57, 126.98);
    const busan = WeatherPlace('부산광역시', 35.18, 129.08);
    final seoulResult = find.byKey(const Key('weather-region-서울특별시'));
    final busanResult = find.byKey(const Key('weather-region-부산광역시'));

    await tester.enterText(query, '서울');
    await tester.enterText(query, '부산');
    expect(regions.requests.map((r) => r.$1), ['서울', '부산']);
    regions.requests[1].$2.complete([busan]);
    await tester.pumpAndSettle();
    expect(busanResult, findsOneWidget);
    regions.requests[0].$2.completeError(const FormatException('이전 검색 오류'));
    await tester.pumpAndSettle();
    expect(busanResult, findsOneWidget);
    expect(find.text('이전 검색 오류'), findsNothing);

    await tester.enterText(query, '서울');
    await tester.enterText(query, '서');
    regions.requests[2].$2.complete([seoul]);
    await tester.pumpAndSettle();
    expect(seoulResult, findsNothing);
    expect(busanResult, findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.enterText(query, '서울');
    await tester.enterText(query, '');
    regions.requests[3].$2.complete([seoul]);
    await tester.pumpAndSettle();
    expect(seoulResult, findsNothing);

    await tester.enterText(query, '서울');
    await tester.pumpWidget(const SizedBox.shrink());
    regions.requests[4].$2.complete([seoul]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test(
    'shared weather request completes, deduplicates, caches and retries after failure',
    () async {
      final service = ControlledWeatherService();
      final app = AppState(weatherService: service);
      addTearDown(app.dispose);
      final place = WeatherPlace.choices.first;
      final first = app.forecastForPlace(place);
      expect(identical(first, app.forecastForPlace(place)), isTrue);
      final forecast = WeatherForecast.fromJson(
        weatherFixture(),
        place: place,
        fetchedAt: DateTime.now().toUtc(),
      );
      service.requests.single.$2.complete(forecast);
      expect(await first.timeout(const Duration(seconds: 2)), same(forecast));
      expect(await app.forecastForPlace(place), same(forecast));
      expect(service.requests.length, 1);
      final failed = app.forecastForPlace(place, refresh: true);
      final expectation = expectLater(failed, throwsA(isA<WeatherFailure>()));
      service.requests.last.$2.completeError(const WeatherFailure('offline'));
      await expectation;
      final retry = app.forecastForPlace(place, refresh: true);
      service.requests.last.$2.complete(forecast);
      expect(await retry.timeout(const Duration(seconds: 2)), same(forecast));
      expect(service.requests.length, 3);
    },
  );

  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets(
    'loading, error, retry, success, refresh and no duplicate request on sport change',
    (tester) async {
      final service = ControlledWeatherService();
      await showWeather(tester, service);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      service.requests.first.$2.completeError(
        const WeatherFailure('인터넷 연결을 확인해주세요.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('인터넷 연결을 확인해주세요.'), findsOneWidget);
      expect(find.byKey(const Key('weather-score')), findsNothing);
      await tester.ensureVisible(find.text('다시 시도'));
      await tester.tap(find.text('다시 시도'));
      await tester.pump();
      service.succeed(1);
      await tester.pumpAndSettle();
      expect(find.text('현재 위치 · 현재 날씨'), findsOneWidget);
      expect(service.requests.first.$1.latitude, 37.5067);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, '런닝'));
      await tester.tap(find.widgetWithText(ChoiceChip, '런닝'));
      await tester.pumpAndSettle();
      expect(service.requests, hasLength(2));
      await tester.ensureVisible(find.byKey(const Key('weather-refresh')));
      await tester.tap(find.byKey(const Key('weather-refresh')));
      await tester.pump();
      expect(service.requests, hasLength(3));
      expect(find.byKey(const Key('weather-score')), findsNothing);
      service.succeed(2);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('weather-hour-1')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live-weather-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('weather-hour-1')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('weather-score')),
        -200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live-weather-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('64 / 100'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('late response from old place cannot replace selected place', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    await showWeather(tester, service);
    await searchRegion(tester, '서울특별시 동작구 흑석동');
    await tester.scrollUntilVisible(
      find.byKey(const Key('weather-region-서울특별시 동작구 흑석동')),
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('weather-region-서울특별시 동작구 흑석동')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(service.requests, hasLength(2));
    service.succeed(1);
    await tester.pumpAndSettle();
    service.succeed(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('서울특별시 동작구 흑석동 · 현재 날씨'),
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('서울특별시 동작구 흑석동 · 현재 날씨'), findsOneWidget);
    expect(find.text('현재 위치 · 현재 날씨'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
  testWidgets('pending response after screen disposal is ignored', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    await showWeather(tester, service);
    await tester.pumpWidget(const SizedBox.shrink());
    service.succeed(0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'small screen and 200 percent dark text can scroll without overflow',
    (tester) async {
      final service = ControlledWeatherService();
      await showWeather(tester, service, scale: 2);
      service.succeed(0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('지수 산정 이유'),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live-weather-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('지수 산정 이유'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('지수 산정 이유'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('weather-hour-23')),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live-weather-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('home weather entry opens the integrated profile calendar', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    final app = AppState(
      weatherService: service,
      calendarWeatherService: service,
      locationService: TestLocationService(),
    );
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: const ExerciseAssistApp(initialLocation: '/sports'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('실시간 운동 날씨'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    service.succeed(0);
    await tester.pumpAndSettle();
    expect(find.byType(LiveWeatherScreen), findsNothing);
    expect(find.byType(WorkoutCalendar), findsOneWidget);
    expect(find.byKey(const Key('calendar-weather-summary')), findsOneWidget);
    expect(find.byKey(const Key('weather-region-query')), findsNothing);
    expect(find.text('내정보'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });

  testWidgets('denied location offers region search and GPS retry', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    final location = TestLocationService(
      failure: const LocationFailure('위치 권한이 거부되었어요.'),
    );
    await showWeather(tester, service, location: location);
    await tester.pumpAndSettle();
    expect(service.requests, isEmpty);
    expect(find.text('위치 권한이 거부되었어요.'), findsOneWidget);
    await searchRegion(tester, '흑석동');
    final result = find.byKey(const Key('weather-region-서울특별시 동작구 흑석동'));
    await tester.scrollUntilVisible(
      result,
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(result);
    await tester.pump();
    expect(service.requests.single.$1.name, '서울특별시 동작구 흑석동');
    service.succeed(0);
    await tester.pumpAndSettle();
    location.failure = null;
    await tester.ensureVisible(
      find.byKey(const Key('weather-current-location')),
    );
    await tester.tap(find.byKey(const Key('weather-current-location')));
    await tester.pump();
    expect(service.requests.last.$1.name, '현재 위치');
    expect(location.requests, 2);
    service.succeed(1);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'late GPS does not override region selection or disposed screen',
    (tester) async {
      final service = ControlledWeatherService();
      final gps = Completer<GeoPoint>();
      await showWeather(
        tester,
        service,
        location: TestLocationService(pending: gps.future),
      );
      await searchRegion(tester, '동작구');
      final result = find.byKey(const Key('weather-region-서울특별시 동작구'));
      await tester.scrollUntilVisible(
        result,
        120,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('live-weather-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(result);
      await tester.pump();
      gps.complete(const GeoPoint(35.1, 129.0));
      await tester.pump();
      expect(service.requests, hasLength(1));
      expect(service.requests.single.$1.name, '서울특별시 동작구');
      service.succeed(0);
      await tester.pumpAndSettle();
      final pending = Completer<GeoPoint>();
      await tester.pumpWidget(const SizedBox.shrink());
      await showWeather(
        tester,
        service,
        location: TestLocationService(pending: pending.future),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      pending.complete(const GeoPoint(37, 127));
      await tester.pumpAndSettle();
      expect(service.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search validation, empty results, input limit and rotation', (
    tester,
  ) async {
    final service = ControlledWeatherService();
    await showWeather(tester, service);
    service.succeed(0);
    await tester.pumpAndSettle();
    await searchRegion(tester, ' ');
    expect(find.text('지역명을 2자 이상 입력해주세요'), findsOneWidget);
    await searchRegion(tester, '없는지역이름');
    await tester.scrollUntilVisible(
      find.text('검색 결과가 없어요. 시·구·동 이름을 확인해주세요.'),
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('검색 결과가 없어요. 시·구·동 이름을 확인해주세요.'), findsOneWidget);
    await searchRegion(tester, '서울특별시 동작구 흑석동' * 30);
    await tester.scrollUntilVisible(
      find.byKey(const Key('weather-region-query')),
      -120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final field = tester.widget<TextField>(
      find.byKey(const Key('weather-region-query')),
    );
    expect(field.controller!.text.length, lessThanOrEqualTo(80));
    await searchRegion(tester, '서울', keyboard: true);
    await tester.scrollUntilVisible(
      find.byKey(const Key('weather-region-서울특별시')),
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('live-weather-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byKey(const Key('weather-region-서울특별시')), findsOneWidget);
    tester.view.physicalSize = const Size(740, 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(360, 740);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weather-region-서울특별시')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
