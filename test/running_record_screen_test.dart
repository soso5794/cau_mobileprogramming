import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/running_record_screen.dart';
import 'package:exercise_assist/running/running_record_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'dart:typed_data';
import 'support/member_test_support.dart';
import 'support/running_test_support.dart';
import 'package:exercise_assist/running/demo_running_records.dart';
import 'support/l10n_finders.dart';

void main() {
  testWidgets(
    'demo account shows three preview records and opens GPS detail without an importer',
    (tester) async {
      RunningRecordDetailScreen.tileProvider = _BrokenTiles();
      addTearDown(() => RunningRecordDetailScreen.tileProvider = null);
      final b = TestRunningRecords()..status = RunningAvailability.unsupported;
      final c = RunningRecordController(b, b, demoSamples: demoRunningRecords);
      final app = makeApp(runningRecords: c);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(tester, app, location: '/me/running-records');
      expect(c.records, hasLength(3));
      expect(find.text('테스트용 예시 기록 3개가 포함되어 있어요.'), findsOneWidget);
      expect(find.text('한강 아침 러닝'), findsOneWidget);
      await tap(tester, find.text('한강 아침 러닝'));
      expect(find.text('테스트용 예시 기록 · 경로와 수치는 가상 데이터예요.'), findsOneWidget);
      await tester.scrollUntilVisible(find.byType(FlutterMap), 200);
      await tester.pumpAndSettle();
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(b.saved, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'GPS detail preserves metrics and route when map backgrounds fail and rotates',
    (tester) async {
      RunningRecordDetailScreen.tileProvider = _BrokenTiles();
      addTearDown(() => RunningRecordDetailScreen.tileProvider = null);
      final b = TestRunningRecords();
      final c = RunningRecordController(b, b);
      final app = makeApp(runningRecords: c);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await c.importRecord('run');
      final router = await openApp(
        tester,
        app,
        location: '/me/running-records/run',
      );
      await tester.pumpAndSettle();
      expect(find.text('러닝 상세'), findsOneWidget);
      expect(find.textContaining('5:18 /km'), findsOneWidget);
      await tester.scrollUntilVisible(find.byType(FlutterMap), 200);
      await tester.pumpAndSettle();
      expect(find.textContaining('지도 배경을 불러오지 못했어요.'), findsOneWidget);
      expect(find.byType(PolylineLayer), findsOneWidget);
      tester.view.physicalSize = const Size(844, 390);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        router.routeInformationProvider.value.uri.path,
        '/me/running-records/run',
      );
    },
  );
  testWidgets(
    'profile menu imports once and returns to saved list without source badge',
    (tester) async {
      final b = TestRunningRecords();
      final c = RunningRecordController(b, b);
      final app = makeApp(runningRecords: c);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final router = await openApp(tester, app, location: '/me');
      await keyTap(tester, 'profile-tab-calendar');
      await tap(tester, find.text('러닝 기록'));
      expect(find.byType(RunningRecordScreen), findsOneWidget);
      await tap(tester, find.byKey(const Key('import-running-records')));
      await tap(tester, find.text('야외 러닝'));
      expect(find.text('기록을 저장했어요.'), findsOneWidget);
      await tapBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('야외 러닝'), findsOneWidget);
      expect(find.text('삼성헬스에서 가져옴·출처 확인'), findsNothing);
      expect(c.records, hasLength(1));
      expect(
        router.routeInformationProvider.value.uri.path,
        '/me/running-records',
      );
    },
  );
  testWidgets(
    'empty and unsupported states remain usable with large text in landscape',
    (tester) async {
      final b = TestRunningRecords()..status = RunningAvailability.unsupported;
      final c = RunningRecordController(b, b);
      final app = makeApp(runningRecords: c);
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(
        tester,
        app,
        location: '/me/running-records',
        size: const Size(844, 390),
        scale: 2,
      );
      await tap(tester, find.byKey(const Key('import-running-records')));
      expect(c.error, contains('Android'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('long titles and GPS consent rejection do not overflow or save', (
    tester,
  ) async {
    final b = TestRunningRecords()
      ..available = [sampleRun(title: '긴 러닝 기록 제목 ' * 40)]
      ..routeGranted = false;
    final c = RunningRecordController(b, b);
    final app = makeApp(runningRecords: c);
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(
      tester,
      app,
      location: '/me/running-records',
      size: const Size(390, 844),
      scale: 2,
    );
    await tap(tester, find.byKey(const Key('import-running-records')));
    await tap(tester, find.text('긴 러닝 기록 제목 ' * 40));
    expect(c.records, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

class _BrokenTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(Uint8List(0));
}
