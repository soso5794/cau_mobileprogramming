import 'dart:convert';
import 'dart:async';
import 'package:exercise_assist/running/facing_direction_source.dart';
import 'package:exercise_assist/running/running_session_map.dart';
import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/running_record_screen.dart';
import 'package:exercise_assist/running/running_session_controller.dart';
import 'package:exercise_assist/running/running_session_screen.dart';
import 'package:exercise_assist/running/run_location_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/member_test_support.dart';
import 'support/running_test_support.dart';
import 'support/measurement_test_support.dart';

class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );
}

class _Facing implements FacingDirectionSource {
  late final values = StreamController<double?>.broadcast(sync: true);
  int calls = 0;
  @override
  Stream<double?> watch({
    bool requestPermission = false,
    double? latitude,
    double? longitude,
  }) {
    calls++;
    return values.stream;
  }
}

void main() {
  late _Facing facing;
  setUp(() {
    facing = _Facing();
    RunningSessionScreen.facingDirectionSource = facing;
  });
  tearDown(() async {
    RunningSessionScreen.facingDirectionSource = null;
    await facing.values.close();
  });
  setUp(() => RunningSessionScreen.tileProvider = _Tiles());
  tearDown(() => RunningSessionScreen.tileProvider = null);
  testWidgets(
    'home start, rotation, pause, finish and save opens detail and calendar',
    (tester) async {
      final base = DateTime.utc(2026, 12, 4, 10);
      var time = base;
      var mono = Duration.zero;
      final gps = FakeRunLocation(RunFix(37.5, 127, base, 4));
      final backend = TestRunningRecords();
      final store = MemoryMeasuredStore();
      final records = RunningRecordController(
        backend,
        backend,
        measuredStore: store,
      );
      final session = RunningSessionController(
        records,
        location: gps,
        now: () => time,
        monotonic: () => mono,
      );
      final app = makeApp(runningRecords: records, runningSession: session);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      RunningRecordDetailScreen.tileProvider = _Tiles();
      addTearDown(() {
        RunningRecordDetailScreen.tileProvider = null;
        gps.fixes.close();
      });
      final router = await openApp(tester, app);
      await keyTap(tester, 'home-start-running');
      expect(router.routeInformationProvider.value.uri.path, '/running');
      expect(find.byKey(const Key('running-live-map')), findsOneWidget);
      expect(find.byKey(const Key('running-location-dot')), findsOneWidget);
      expect(session.session, isNull);
      final mapSize = tester.getSize(find.byKey(const Key('running-live-map')));
      expect(mapSize.height, greaterThan(400));
      expect(find.byKey(const Key('running-compass')), findsOneWidget);
      expect(find.byTooltip('러닝 시작'), findsOneWidget);
      expect(find.byKey(const Key('finish-running-session')), findsNothing);
      await keyTap(tester, 'start-running-session');
      expect(find.byTooltip('일시정지'), findsOneWidget);
      expect(find.byKey(const Key('start-running-session')), findsNothing);
      expect(find.byTooltip('측정 종료'), findsOneWidget);
      time = base.add(const Duration(seconds: 10));
      mono = const Duration(seconds: 10);
      gps.fixes.add(RunFix(37.5002, 127, time, 4));
      await tester.pumpAndSettle();
      final marker = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(marker.markers.single.point.latitude, 37.5002);
      final map = tester.widget<FlutterMap>(
        find.byKey(const Key('running-live-map')),
      );
      expect(
        map.mapController!.camera.center.latitude,
        closeTo(37.5002, .00001),
      );
      // The live dot follows a valid fix even below the route sampling distance.
      time = base.add(const Duration(seconds: 11));
      gps.fixes.add(RunFix(37.500205, 127, time, 4));
      await tester.pumpAndSettle();
      expect(session.session!.points.length, 2);
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers
            .single
            .point
            .latitude,
        37.500205,
      );
      // Exploring the map stops camera following, but not the live marker.
      final liveMap = find.byKey(const Key('running-live-map'));
      await tester.drag(liveMap, const Offset(80, 40));
      await tester.pumpAndSettle();
      final explored = map.mapController!.camera.center;
      time = base.add(const Duration(seconds: 12));
      gps.fixes.add(RunFix(37.50021, 127, time, 4, heading: 90, speed: 2));
      await tester.pumpAndSettle();
      expect(map.mapController!.camera.center, explored);
      await keyTap(tester, 'running-recenter');
      expect(
        map.mapController!.camera.center.latitude,
        closeTo(37.50021, .00001),
      );
      expect(map.mapController!.camera.rotation % 360, closeTo(270, .01));
      await keyTap(tester, 'running-compass');
      expect(map.mapController!.camera.rotation % 360, closeTo(0, .01));
      final id = session.session!.id;
      tester.view.physicalSize = const Size(844, 390);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(session.session!.id, id);
      expect(session.elapsed.inSeconds, 10);
      expect(find.byTooltip('정북 고정 · 진행 방향으로 전환'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await keyTap(tester, 'pause-running-session');
      expect(find.byTooltip('측정 재개'), findsOneWidget);
      expect(find.byTooltip('일시정지'), findsNothing);
      expect(find.byTooltip('측정 종료'), findsOneWidget);
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers
            .single
            .point
            .latitude,
        37.50021,
      );
      time = base.add(const Duration(seconds: 60));
      mono = const Duration(seconds: 60);
      expect(session.elapsed.inSeconds, 10);
      await keyTap(tester, 'finish-running-session');
      final title = find.byKey(const Key('running-title'));
      await tester.ensureVisible(title);
      await tester.enterText(title, '아침 러닝 ' * 30);
      expect(tester.widget<TextField>(title).controller!.text.length, 60);
      await tester.enterText(title, '직접 측정한 러닝');
      await keyTap(tester, 'save-running-session');
      expect(
        router.routeInformationProvider.value.uri.path,
        '/me/running-records/$id',
      );
      expect(find.text('직접 측정한 러닝'), findsOneWidget);
      expect(app.calendarEvents.any((e) => e.id == 'running-$id'), isTrue);
      expect(records.records.single.isMeasured, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'permission failure, retry and back retain a paused session; discard requires confirmation',
    (tester) async {
      final gps = FakeRunLocation(RunFix(37.5, 127, DateTime.now(), 4))
        ..denied = true;
      final backend = TestRunningRecords();
      final records = RunningRecordController(
        backend,
        backend,
        measuredStore: MemoryMeasuredStore(),
      );
      final app = makeApp(runningRecords: records, runningLocationSource: gps);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      // Reopening a page must pick up the current foreground state even if the
      // previous page missed the OS resume notification while it was closed.
      app.runningSession.didChangeAppLifecycleState(AppLifecycleState.paused);
      final router = await openApp(
        tester,
        app,
        location: '/running',
        size: const Size(320, 640),
        scale: 2,
      );
      addTearDown(() => gps.fixes.close());
      expect(find.byKey(const Key('running-live-map')), findsOneWidget);
      expect(find.byKey(const Key('running-location-dot')), findsNothing);
      await keyTap(tester, 'start-running-session');
      expect(app.runningSession.error, contains('위치 권한'));
      expect(find.text('위치 권한을 허용해주세요.'), findsWidgets);
      expect(tester.takeException(), isNull);
      gps.denied = false;
      gps.first = RunFix(37.5, 127, DateTime.now(), 4);
      await keyTap(tester, 'start-running-session');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/sports');
      expect(app.runningSession.session!.phase, RunPhase.paused);
      await keyTap(tester, 'home-start-running');
      await tap(tester, find.text('기록 버리기'));
      await tap(tester, find.text('계속 보관'));
      expect(app.runningSession.session, isNotNull);
      await tap(tester, find.text('기록 버리기'));
      await tap(tester, find.text('기록 버리기').last);
      expect(app.runningSession.session, isNull);
      expect(records.draft, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stationary sensor updates fan; bad data, background and stale readings hide it',
    (tester) async {
      final gps = FakeRunLocation(RunFix(37.5, 127, DateTime.now(), 4));
      final backend = TestRunningRecords();
      final records = RunningRecordController(
        backend,
        backend,
        measuredStore: MemoryMeasuredStore(),
      );
      final app = makeApp(runningRecords: records, runningLocationSource: gps);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(tester, app, location: '/running');
      addTearDown(() => gps.fixes.close());
      final dot = tester.getCenter(
        find.byKey(const Key('running-location-dot')),
      );
      expect(facing.calls, greaterThan(0));
      expect(facing.values.hasListener, isTrue);
      facing.values.add(30);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RunningSessionMap>(find.byType(RunningSessionMap))
            .facingHeading,
        30,
      );
      expect(find.byKey(const Key('running-facing-cone')), findsOneWidget);
      facing.values.add(120);
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byKey(const Key('running-location-dot'))),
        dot,
      );
      expect(app.runningSession.session, isNull);
      final rotation = tester.widget<AnimatedRotation>(
        find.byKey(const Key('running-facing-cone')),
      );
      expect(rotation.turns * 360, closeTo(120, .01));
      facing.values.add(double.nan);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('running-facing-cone')), findsNothing);
      facing.values.add(359);
      await tester.pumpAndSettle();
      facing.values.add(1);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AnimatedRotation>(
              find.byKey(const Key('running-facing-cone')),
            )
            .turns
            .abs(),
        lessThan(.1),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('running-facing-cone')), findsNothing);
      facing.values.add(90);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      expect(facing.values.hasListener, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('running-facing-cone')), findsNothing);
      facing.values.add(180);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('running-facing-cone')), findsOneWidget);
      facing.values.addError(StateError('sensor unavailable'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('running-facing-cone')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
