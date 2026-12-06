import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:exercise_assist/screens/map_screen.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import 'map_test.dart'
    show
        FakeLocationService,
        mapController,
        openMap,
        showLayer,
        showMapOverview;
import 'support/member_test_support.dart';

const unmappedHint = '위치 정보가 없는 모집글은 지도에 표시되지 않아요.';
const zoomHint = '확대하면 코트가 더 보여요.';

Future<ValueNotifier<bool>> mountMap(
  WidgetTester tester, {
  AppState? state,
}) async {
  final app =
      state ??
      makeApp(locationService: FakeLocationService(SportPlaces.defaultCenter));
  await app.members.initialize();
  final active = ValueNotifier(true);
  final oldTiles = MapScreen.showTiles;
  MapScreen.showTiles = false;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: app,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: active,
            builder: (context, enabled, child) =>
                TickerMode(enabled: enabled, child: child!),
            child: const MapScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    active.dispose();
    app.dispose();
    MapScreen.showTiles = oldTiles;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  return active;
}

void main() {
  testWidgets('위치 없는 글 안내는 4초 후 숨기며 입력 중 타이머를 연장하지 않는다', (tester) async {
    await mountMap(tester);
    expect(find.text(unmappedHint), findsOneWidget);
    expect(find.textContaining('장소는 위 필터로'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(unmappedHint), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '서울',
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(unmappedHint), findsNothing);
    expect(find.byKey(const ValueKey('map-hint')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('모집글 표시를 끄면 즉시 숨기고 다시 켜도 같은 방문에는 반복하지 않는다', (tester) async {
    await mountMap(tester);
    expect(find.text(unmappedHint), findsOneWidget);
    final toggle = find.byKey(const ValueKey('map-posts-toggle'));
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text(unmappedHint), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text(unmappedHint), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('기간 필터로 글이 없어지면 위치 누락 안내를 숨긴다', (tester) async {
    await mountMap(tester);
    final period = find.byKey(const ValueKey('map-post-period'));
    await tester.drag(
      find.ancestor(
        of: find.byKey(const ValueKey('map-posts-toggle')),
        matching: find.byType(ListView),
      ),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(period);
    await tester.pumpAndSettle();
    await tester.tap(period);
    await tester.pump();
    expect(find.text(unmappedHint), findsNothing);
    expect(find.text('오늘'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('확대 안내는 13 경계에서 즉시 숨기고 축소해도 반복하지 않는다', (tester) async {
    await mountMap(tester);
    await showLayer(tester, '농구');
    expect(find.text(unmappedHint), findsNothing);
    const center = SportPlaces.defaultCenter;
    mapController(tester).move(LatLng(center.latitude, center.longitude), 12.9);
    await tester.pump();
    expect(find.text(zoomHint), findsOneWidget);
    mapController(tester).move(LatLng(center.latitude, center.longitude), 13);
    await tester.pump();
    expect(find.text(zoomHint), findsNothing);
    mapController(tester).move(LatLng(center.latitude, center.longitude), 12);
    await tester.pumpAndSettle();
    expect(find.text(zoomHint), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('지도 이동은 확대 안내의 4초 타이머를 연장하지 않는다', (tester) async {
    await mountMap(tester);
    await showLayer(tester, '농구');
    const center = SportPlaces.defaultCenter;
    mapController(tester).move(LatLng(center.latitude, center.longitude), 12);
    await tester.pumpAndSettle();
    expect(find.text(zoomHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    mapController(tester).move(const LatLng(37.52, 126.97), 12.5);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(zoomHint), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('탭 이탈 시 안내를 숨기고 복귀 시 새로운 4초 동안 표시한다', (tester) async {
    final active = await mountMap(tester);
    expect(find.text(unmappedHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    active.value = false;
    await tester.pump();
    expect(find.text(unmappedHint), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    active.value = true;
    await tester.pumpAndSettle();
    expect(find.text(unmappedHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(unmappedHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(unmappedHint), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('안내 표시 중 화면을 닫아도 남은 타이머가 없다', (tester) async {
    await mountMap(tester);
    expect(find.text(unmappedHint), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('좌표 있는 글이 있으면 위치 없는 글이 섞여도 누락 안내를 띄우지 않는다', (tester) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    final start = DateTime.now().add(const Duration(days: 1));
    expect(
      await app.members.publishRecruitment(
        RecruitmentInput(
          sport: '농구',
          start: start,
          end: start.add(const Duration(hours: 1)),
          place: '테스트 코트',
          minPeople: 2,
          maxPeople: 6,
          intensity: '보통',
          fields: const {'경기 방식': '3대3'},
          details: '',
          allowMerge: true,
          location: const RecruitmentLocation(
            name: '테스트 코트',
            latitude: 37.53,
            longitude: 126.98,
          ),
        ),
        const RecruitmentDraft('테스트 모집글', '농구화 필수'),
        ownerId: 'demo-basketball',
      ),
      isTrue,
    );
    await mountMap(tester, state: app);
    expect(find.text(unmappedHint), findsNothing);
    expect(find.text('테스트 모집글'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('실제 하단 탭에서 나갔다 돌아오면 확대 안내를 다시 표시할 수 있다', (tester) async {
    final location = FakeLocationService(SportPlaces.defaultCenter);
    await openMap(tester, location: location, layers: const ['농구']);
    await showMapOverview(tester);
    expect(find.text(zoomHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(zoomHint), findsNothing);
    await tap(tester, find.widgetWithText(NavigationDestination, '홈'));
    // Keep the explored zoom on return; successful auto-location would resolve
    // the hint condition immediately by moving to zoom 13.
    location.result = const LocationFailure('현재 위치를 확인할 수 없어요.');
    await tap(tester, find.widgetWithText(NavigationDestination, '지도'));
    expect(find.text(zoomHint), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
