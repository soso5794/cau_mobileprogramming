import 'package:exercise_assist/map/map_attribution.dart';
import 'dart:async';
import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/map/place_sheet.dart';
import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/recruitment/place_search_service.dart';
import 'package:exercise_assist/recruitment/recruitment_create_screen.dart';
import 'package:exercise_assist/screens/map_screen.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'dart:convert';

import 'support/member_test_support.dart';
import 'support/weather_fixture.dart';

/// 즉시 고정 예보를 돌려주는 가짜 날씨 서비스 (네트워크 없음).
class FixtureWeatherService implements WeatherService {
  final requested = <WeatherPlace>[];
  @override
  Future<WeatherForecast> fetch(WeatherPlace place) async {
    requested.add(place);
    return WeatherForecast.fromJson(
      weatherFixture(
        at: DateTime.now().toUtc().subtract(const Duration(hours: 24)),
      ),
      place: place,
      fetchedAt: DateTime.now().toUtc(),
    );
  }

  @override
  void close() {}
}

class FakeLocationService implements LocationService {
  FakeLocationService(this.result);
  Object result; // GeoPoint, Future<GeoPoint> 또는 LocationFailure
  int requests = 0;
  @override
  Future<GeoPoint> current() async {
    requests++;
    final r = result;
    if (r is GeoPoint) return r;
    if (r is Future<GeoPoint>) return r;
    throw r;
  }
}

MapController mapController(WidgetTester tester) =>
    tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;

void expectCenter(WidgetTester tester, GeoPoint point) {
  final camera = mapController(tester).camera;
  expect(camera.center.latitude, closeTo(point.latitude, 1e-6));
  expect(camera.center.longitude, closeTo(point.longitude, 1e-6));
}

Future<void> showMapOverview(WidgetTester tester) async {
  // Explore the wider area before checking fixtures outside the nearby view.
  const center = SportPlaces.defaultCenter;
  mapController(tester).move(LatLng(center.latitude, center.longitude), 12);
  // Visible markers refresh after the camera's 200 ms debounce.
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}

/// 지도 2줄 '장소' 필터(농구장·축구장·러닝 스팟)를 켜거나 끈다.
Future<void> showLayer(WidgetTester tester, String sport) async {
  final chip = find.byKey(ValueKey('map-layer-$sport'));
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

/// 지도 탭을 연다. 기본 화면은 모집글만 보이므로, 장소 테스트용으로 [layers]를 켠다.
Future<void> openMap(
  WidgetTester tester, {
  LocationService? location,
  List<String> layers = const ['축구'],
}) async {
  final app = makeApp(
    weatherService: FixtureWeatherService(),
    locationService: location ?? FakeLocationService(SportPlaces.defaultCenter),
  );
  final router = await openApp(tester, app);
  await demoLogin(tester);
  router.go('/map');
  await tester.pumpAndSettle();
  for (final sport in layers) {
    await showLayer(tester, sport);
  }
}

void main() {
  group('SportPlaces (순수 로직)', () {
    test('장소 id는 겹치지 않고, 좌표는 국내 범위, 종목은 지도 지원 종목만', () {
      final ids = SportPlaces.all.map((p) => p.id).toSet();
      expect(ids.length, SportPlaces.all.length);
      for (final p in SportPlaces.all) {
        expect(p.latitude, inInclusiveRange(33, 39));
        expect(p.longitude, inInclusiveRange(124, 132));
        expect(p.sports, isNotEmpty);
        expect(p.sports.every(SportPlaces.mapSports.contains), isTrue);
      }
    });

    test('가져온 장소·러닝 스팟: id·이름이 겹치지 않고 서울 범위, 출처 표시', () {
      final all = SportPlaces.everything;
      expect(all.map((p) => p.id).toSet().length, all.length);
      expect(all.map((p) => p.name).toSet().length, all.length);
      for (final p in [...SportPlaces.imported, ...SportPlaces.runningSpots]) {
        expect(p.latitude, inInclusiveRange(37.4, 37.75), reason: p.name);
        expect(p.longitude, inInclusiveRange(126.7, 127.25), reason: p.name);
        expect(p.sports.every(SportPlaces.mapSports.contains), isTrue);
        expect(SportPlaces.byName(p.name), same(p));
      }
      for (final p in SportPlaces.imported) {
        expect(p.source, anyOf('OpenStreetMap', startsWith('공공데이터')));
        expect(p.sports.single, anyOf('농구', '축구'));
      }
      expect(SportPlaces.runningSpots.every((p) => p.supports('런닝')), isTrue);
      // 공공데이터 시설은 운영시간·이용료 등 상세 정보를 가진다
      final pub = SportPlaces.imported.where((p) => p.source.startsWith('공공'));
      expect(pub, isNotEmpty);
      expect(pub.every((p) => p.address.startsWith('서울')), isTrue);
    });

    test('장소 필터: 켠 종목의 장소만, 아무것도 안 켜면 없음', () {
      expect(SportPlaces.forLayers({}), isEmpty);
      final basket = SportPlaces.forLayers({'농구'});
      expect(basket, isNotEmpty);
      expect(basket.every((p) => p.supports('농구')), isTrue);
      final run = SportPlaces.forLayers({'런닝'});
      expect(run.map((p) => p.id), contains('run-seokchon'));
      expect(run.any((p) => p.kind == '실내 체육관'), isFalse);
    });

    test('가까운 순 카드 목록: 종목 필터·개수 제한', () {
      const cau = GeoPoint(37.5053, 126.9571);
      final near = SportPlaces.nearest(cau, sport: '농구', limit: 5);
      expect(near.length, lessThanOrEqualTo(5));
      expect(near.every((p) => p.supports('농구')), isTrue);
      double d(SportPlace p) =>
          distanceKm(cau, GeoPoint(p.latitude, p.longitude));
      for (var i = 1; i < near.length; i++) {
        expect(d(near[i]), greaterThanOrEqualTo(d(near[i - 1])));
      }
      expect(SportPlaces.countFor(null), SportPlaces.everything.length);
    });

    test('하버사인 거리: 같은 점은 0, 중앙대→잠실은 약 10km', () {
      const cau = GeoPoint(37.5053, 126.9571);
      const jamsil = GeoPoint(37.5157, 127.0728);
      expect(distanceKm(cau, cau), 0);
      expect(distanceKm(cau, jamsil), closeTo(10.3, 0.5));
      expect(distanceKm(cau, jamsil), closeTo(distanceKm(jamsil, cau), 1e-9));
    });

    test('거리 표시: 1km 미만은 m, 이상은 km', () {
      expect(formatDistance(0.35), '350m');
      expect(formatDistance(2.345), '2.3km');
    });

    test('종목 필터와 가까운 순 정렬', () {
      final soccer = SportPlaces.visible(sport: '축구');
      expect(soccer, isNotEmpty);
      expect(soccer.every((p) => p.supports('축구')), isTrue);
      expect(SportPlaces.visible().length, SportPlaces.all.length);

      const jamsil = GeoPoint(37.5157, 127.0728);
      final sorted = SportPlaces.visible(origin: jamsil);
      expect(sorted.first.id, 'jamsil');
      for (var i = 1; i < sorted.length; i++) {
        double d(SportPlace p) =>
            distanceKm(jamsil, GeoPoint(p.latitude, p.longitude));
        expect(d(sorted[i]), greaterThanOrEqualTo(d(sorted[i - 1])));
      }
    });
  });

  testWidgets('마커를 누르면 날씨 지수가 보이고 내 장소로 저장된다', (tester) async {
    await openMap(tester);
    await showMapOverview(tester);
    await tester.tap(find.byKey(const ValueKey('marker-cau')));
    await tester.pumpAndSettle();

    expect(find.text('중앙대 서울캠퍼스 운동장'), findsWidgets);
    // 고정 예보(20°C, 바람 2m/s, 비 없음) → 축구/런닝 92점
    expect(find.text('92점 · 좋음'), findsNWidgets(2));

    // 장소 시트가 길어져서(장소 정보·모집글) 저장 칩이 화면 아래에 있을 수 있다 → 먼저 스크롤
    await tester.ensureVisible(find.byKey(const ValueKey('save-cau-축구')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-cau-축구')));
    await tester.pumpAndSettle();
    final chip = tester.widget<FilterChip>(
      find.byKey(const ValueKey('save-cau-축구')),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('지도 진입 시 자동으로 내 위치를 중앙에 두고 가까운 순으로 정렬한다', (tester) async {
    const point = GeoPoint(37.5157, 127.0728);
    final location = FakeLocationService(point);
    await openMap(tester, location: location);
    expect(location.requests, 1);
    expectCenter(tester, point);
    expect(mapController(tester).camera.zoom, 13);
    expect(find.byKey(const ValueKey('map-my-location')), findsOneWidget);
    expect(find.text('0m · 종합운동장'), findsOneWidget);
  });

  testWidgets('자동 위치 조회 실패 시 기본 지도를 유지하고 버튼으로 재시도한다', (tester) async {
    final location = FakeLocationService(
      const LocationFailure('위치 권한이 거부되었어요.'),
    );
    await openMap(tester, location: location, layers: const []);
    expect(location.requests, 1);
    expectCenter(tester, SportPlaces.defaultCenter);
    expect(mapController(tester).camera.zoom, 12);
    expect(find.text('위치 권한이 거부되었어요.'), findsOneWidget);
    const point = GeoPoint(37.5157, 127.0728);
    location.result = point;
    await tester.tap(find.byTooltip('내 위치'));
    await tester.pumpAndSettle();
    expect(location.requests, 2);
    expectCenter(tester, point);
    expect(mapController(tester).camera.zoom, 14);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다른 탭에서 돌아오면 위치를 새로 조회하고 검색과 필터는 유지한다', (tester) async {
    final location = FakeLocationService(SportPlaces.defaultCenter);
    await openMap(tester, location: location);
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '서울',
    );
    expect(location.requests, 1);
    await tap(tester, find.widgetWithText(NavigationDestination, '홈'));
    const point = GeoPoint(37.5157, 127.0728);
    location.result = point;
    await tap(tester, find.widgetWithText(NavigationDestination, '지도'));
    expect(location.requests, 2);
    expectCenter(tester, point);
    expect(mapController(tester).camera.zoom, 13);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('map-search-field')))
          .controller!
          .text,
      '서울',
    );
    expect(find.byKey(const ValueKey('marker-jamsil')), findsOneWidget);
    // Rebuilds and selecting the already open tab preserve an explored view.
    mapController(tester).move(const LatLng(37.5, 126.95), 12);
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(NavigationDestination, '지도'));
    expect(location.requests, 2);
    expectCenter(tester, const GeoPoint(37.5, 126.95));
    expect(tester.takeException(), isNull);
  });

  testWidgets('위치 조회 중 탭을 떠나면 실패 안내를 숨기고 재진입 시 다시 조회한다', (tester) async {
    final pending = Completer<GeoPoint>();
    final location = FakeLocationService(pending.future);
    final app = makeApp(locationService: location);
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    final router = await openApp(tester, app);
    expect(location.requests, 0); // Hidden maps must not request permission.
    router.go('/map');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(location.requests, 1);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('map-locate-button')))
          .onPressed,
      isNull,
    );
    router.go('/sports');
    await tester.pump();
    pending.completeError(const LocationFailure('위치 조회 시간 초과'));
    await tester.pumpAndSettle();
    expect(find.text('위치 조회 시간 초과'), findsNothing);
    location.result = const GeoPoint(37.5157, 127.0728);
    router.go('/map');
    await tester.pumpAndSettle();
    expect(location.requests, 2);
    expectCenter(tester, location.result as GeoPoint);
    expect(tester.takeException(), isNull);
  });

  testWidgets('위치 조회 중 화면 회전이나 중복 진입은 조회를 중복하지 않는다', (tester) async {
    final pending = Completer<GeoPoint>();
    final location = FakeLocationService(pending.future);
    final app = makeApp(locationService: location);
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    final router = await openApp(tester, app);
    router.go('/map');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // A pending location keeps the spinner animating, so use bounded pumps.
    expect(location.requests, 1);
    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    router.go('/sports');
    await tester.pump();
    router.go('/map');
    await tester.pump();
    await tester.pump();
    expect(location.requests, 1);
    const point = GeoPoint(37.5157, 127.0728);
    pending.complete(point);
    await tester.pumpAndSettle();
    expectCenter(tester, point);
    expect(tester.takeException(), isNull);
  });

  testWidgets('장소·주소 검색: 결과 선택 시 빨간 핀이 생기고 핀에서 날씨를 본다', (tester) async {
    MapScreen.showTiles = false;
    final requests = <String>[];
    final service = PlaceSearchService(
      baseUrl: Uri.parse('http://127.0.0.1:8787'),
      client: MockClient((request) async {
        requests.add(request.url.path);
        final query = (jsonDecode(request.body) as Map)['query'];
        expect(query, '흑석로 84');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'results': [
                {
                  'name': '중앙대학교',
                  'address': '서울 동작구 흑석로 84',
                  'latitude': 37.5045,
                  'longitude': 126.9572,
                },
              ],
            }),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final app = makeApp(weatherService: FixtureWeatherService());
    await app.members.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(body: MapScreen(searchService: service)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 기존 운동 장소 마커는 그대로 있다.
    await showLayer(tester, '축구'); // 장소는 필터를 켜야 보인다
    expect(find.byKey(const ValueKey('marker-cau')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '흑석로 84',
    );
    await tester.tap(find.byKey(const ValueKey('map-search-button')));
    await tester.pumpAndSettle();
    expect(requests, ['/api/places/search']);
    expect(find.text('서울 동작구 흑석로 84'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search-result-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('marker-search')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-result-0')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('marker-search')));
    await tester.pumpAndSettle();
    expect(find.text('92점 · 좋음'), findsWidgets); // 기존 날씨 시트 재사용
  });

  testWidgets('검색 서버가 꺼져 있으면 안내 문구를 보여준다', (tester) async {
    MapScreen.showTiles = false;
    final service = PlaceSearchService(
      baseUrl: Uri.parse('http://127.0.0.1:8787'),
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    final app = makeApp(weatherService: FixtureWeatherService());
    await app.members.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(body: MapScreen(searchService: service)),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '중앙대',
    );
    await tester.tap(find.byKey(const ValueKey('map-search-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('장소 검색 서버에 연결할 수 없어요'), findsOneWidget);
    await showLayer(tester, '축구'); // 장소는 필터를 켜야 보인다
    expect(find.byKey(const ValueKey('marker-cau')), findsOneWidget);
  });
  testWidgets('late search results are discarded after query changes', (
    tester,
  ) async {
    MapScreen.showTiles = false;
    final response = Completer<http.Response>();
    final service = PlaceSearchService(
      baseUrl: Uri.parse('http://127.0.0.1:8787'),
      client: MockClient((_) => response.future),
    );
    final app = makeApp(weatherService: FixtureWeatherService());
    await app.members.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(body: MapScreen(searchService: service)),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '중앙대',
    );
    await tester.tap(find.byKey(const ValueKey('map-search-button')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '잠실',
    );
    response.complete(
      http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'results': [
              {
                'name': '오래된 검색 결과',
                'address': '이전 주소',
                'latitude': 37.5,
                'longitude': 127.0,
              },
            ],
          }),
        ),
        200,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('오래된 검색 결과'), findsNothing);
    await showLayer(tester, '축구'); // 장소는 필터를 켜야 보인다
    expect(find.byKey(const ValueKey('marker-cau')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'map attribution stays visible at 200 percent on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2)),
              child: MapAttribution(),
            ),
          ),
        ),
      );
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('장소 시트의 "이 장소로 모집하기"는 장소·좌표를 채운 작성 화면을 연다', (tester) async {
    await openMap(tester);
    await showMapOverview(tester);
    await tester.tap(find.byKey(const ValueKey('marker-cau')));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('place-create-recruitment')));

    expect(find.byType(RecruitmentCreateScreen), findsOneWidget);
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('recruitment-place')),
    );
    expect(field.controller!.text, '중앙대 서울캠퍼스 운동장');
    expect(tester.takeException(), isNull);
  });

  testWidgets('기본 화면은 모집글만: 장소는 필터를 켜야 보인다', (tester) async {
    await openMap(tester, layers: const []);
    await showMapOverview(tester);
    expect(find.byKey(const ValueKey('marker-cau')), findsNothing);
    expect(find.textContaining('장소는 위 필터로 켜서 보세요'), findsOneWidget);
    await showLayer(tester, '농구');
    expect(
      find.byKey(const ValueKey('marker-cau')),
      findsNothing,
    ); // 중앙대는 축구·런닝 장소
    expect(find.byKey(const ValueKey('marker-boramae')), findsOneWidget);
    await showLayer(tester, '런닝');
    expect(find.byKey(const ValueKey('marker-run-gyeongui')), findsOneWidget);
    await showLayer(tester, '농구'); // 다시 끄기
    expect(
      find.byKey(const ValueKey('marker-boramae')),
      findsOneWidget,
    ); // 보라매는 러닝 장소이기도 함
  });

  testWidgets('공공데이터 장소 시트: 운영시간·이용료, 사진 없음, 출처', (tester) async {
    final app = makeApp(weatherService: FixtureWeatherService());
    await app.members.initialize();
    final gym = SportPlaces.byName('강남구민체육관')!;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(
            body: PlaceSheet(place: gym, service: app.weatherService),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('place-details-${gym.id}')), findsOneWidget);
    expect(find.text(gym.hours), findsOneWidget);
    expect(find.text(gym.fee), findsOneWidget);
    expect(find.text('등록된 사진 없음'), findsOneWidget);
    expect(find.textContaining('공공데이터'), findsWidgets);
    expect(find.text('이 장소의 모집글 0개'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('직접 고른 장소는 모르는 값을 정보 없음으로 보여준다', (tester) async {
    final app = makeApp(weatherService: FixtureWeatherService());
    await app.members.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(
            body: PlaceSheet(
              place: SportPlaces.byName('보라매공원')!,
              service: app.weatherService,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('정보 없음'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
