import 'dart:convert';
import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/running_record_screen.dart';
import 'package:exercise_assist/running/running_session_controller.dart';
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

void main() {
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
      await keyTap(tester, 'start-running-session');
      time = base.add(const Duration(seconds: 10));
      mono = const Duration(seconds: 10);
      gps.fixes.add(RunFix(37.5002, 127, time, 4));
      await tester.pumpAndSettle();
      final id = session.session!.id;
      tester.view.physicalSize = const Size(844, 390);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(session.session!.id, id);
      expect(session.elapsed.inSeconds, 10);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('일시정지'));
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
}
