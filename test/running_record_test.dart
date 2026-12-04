import 'dart:async';
import 'package:exercise_assist/running/running_record.dart';
import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/running_record_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/running_test_support.dart';
import 'package:exercise_assist/running/demo_running_records.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'three demo records have distinct ids, GPS routes and matching paces',
    () {
      final records = demoRunningRecords();
      expect(records, hasLength(3));
      expect(records.map((r) => r.id).toSet(), hasLength(3));
      expect(records.every((r) => r.isExample && r.validRoute), isTrue);
      expect(records.map((r) => r.meters), [5000, 3000, 10000]);
      expect(records.map((r) => r.paceLabel), [
        '5:18 /km',
        '6:45 /km',
        '5:30 /km',
      ]);
    },
  );
  test(
    'demo previews survive reload without writing to store and disappear for real accounts',
    () async {
      final b = TestRunningRecords();
      final c = RunningRecordController(b, b, demoSamples: demoRunningRecords);
      await c.bind('local:demo', isDemo: true);
      expect(c.records, hasLength(3));
      final first = c.records.first.id;
      expect((await c.detail(first))!.validRoute, isTrue);
      await c.reload();
      expect(c.records, hasLength(3));
      expect(b.saved, isEmpty);
      b.status = RunningAvailability.unsupported;
      expect(await c.findCandidates(), isFalse);
      expect(c.records, hasLength(3));
      await c.bind('local:member');
      expect(c.records, isEmpty);
      expect(await c.detail(first), isNull);
      await c.bind('local:demo', isDemo: true);
      expect(c.records, hasLength(3));
      await c.bind(null);
      expect(c.records, isEmpty);
      c.dispose();
    },
  );
  test('5km 26:30 produces 5:18/km using elapsed time', () {
    final r = sampleRun();
    expect(r.validRoute, isTrue);
    expect(r.paceLabel, '5:18 /km');
    expect(r.durationLabel, '0:26:30');
  });
  test('manual, unknown, invalid distance, GPS missing are rejected', () {
    for (final method in [0, 3]) {
      expect(sampleRun(method: method).validSummary, isFalse);
    }
    expect(sampleRun(method: 2).validSummary, isTrue);
    for (final distance in [0.0, -1.0, double.nan, double.infinity]) {
      expect(sampleRun(meters: distance).validSummary, isFalse);
    }
    expect(sampleRun(gps: false).validRoute, isFalse);
    final r = sampleRun();
    expect(
      RunningRecord(
        id: r.id,
        origin: r.origin,
        title: r.title,
        start: r.start,
        end: r.end,
        meters: r.meters,
        recordingMethod: 1,
        route: [r.route.first, r.route.first],
      ).validRoute,
      isFalse,
    );
  });
  test(
    'unsupported, update, permission denial each provide an actionable state',
    () async {
      final backend = TestRunningRecords();
      final c = RunningRecordController(backend, backend);
      await c.bind('local:a');
      backend.status = RunningAvailability.unsupported;
      expect(await c.findCandidates(), isFalse);
      expect(c.error, contains('Android'));
      backend.status = RunningAvailability.updateRequired;
      expect(await c.findCandidates(), isFalse);
      expect(c.canOpenSettings, isTrue);
      backend.status = RunningAvailability.available;
      backend.granted = false;
      expect(await c.findCandidates(), isFalse);
      expect(c.error, contains('권한'));
      backend.granted = true;
      expect(await c.findCandidates(), isTrue);
      c.dispose();
    },
  );
  test(
    'route consent denial and storage failure preserve old records and retry works',
    () async {
      final b = TestRunningRecords();
      final c = RunningRecordController(b, b);
      await c.bind('local:a');
      b.routeGranted = false;
      expect(await c.importRecord('run'), isFalse);
      expect(c.records, isEmpty);
      b.routeGranted = true;
      b.failSave = true;
      expect(await c.importRecord('run'), isFalse);
      expect(c.records, isEmpty);
      b.failSave = false;
      expect(await c.importRecord('run'), isTrue);
      expect(c.records, hasLength(1));
      b.failLoad = true;
      await c.reload();
      expect(c.records, hasLength(1));
      c.dispose();
    },
  );
  test(
    'repeat import updates original, accounts and modes are isolated, controller restores',
    () async {
      final b = TestRunningRecords();
      final c = RunningRecordController(b, b);
      await c.bind('local:a');
      await c.importRecord('run');
      b.available = [sampleRun(meters: 5100)];
      await c.importRecord('run');
      expect(c.records, hasLength(1));
      expect(c.records.single.meters, 5100);
      await c.bind('server:a');
      expect(c.records, isEmpty);
      await c.bind('local:b');
      expect(c.records, isEmpty);
      c.dispose();
      final restored = RunningRecordController(b, b);
      await restored.bind('local:a');
      expect(restored.records.single.meters, 5100);
      restored.dispose();
    },
  );
  test(
    'account switch during consent/import discards result and blocks duplicate taps',
    () async {
      final b = TestRunningRecords()..delayed = Completer<void>();
      final c = RunningRecordController(b, b);
      await c.bind('local:a');
      final pending = c.importRecord('run');
      expect(await c.importRecord('run'), isFalse);
      await c.bind('local:b');
      b.delayed!.complete();
      expect(await pending, isFalse);
      expect(c.records, isEmpty);
      expect(b.saved, isEmpty);
      c.dispose();
    },
  );
  test(
    'native bridge errors are translated and malformed entries do not hide valid summaries',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(AndroidRunningRecords.channel, (
        call,
      ) async {
        if (call.method == 'list') {
          return [
            null,
            {'id': 'broken'},
            {
              'id': 'one',
              'origin': 'provider',
              'title': '러닝',
              'method': 1,
              'start': 1000,
              'end': 2000,
              'meters': 10.0,
            },
          ];
        }
        if (call.method == 'import') {
          throw PlatformException(code: 'no_route', message: 'GPS 경로가 없어요.');
        }
        return null;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(AndroidRunningRecords.channel, null);
      });
      final backend = AndroidRunningRecords();
      expect(await backend.list('a'), hasLength(1));
      await expectLater(
        backend.importRecord('a', 'one'),
        throwsA(
          isA<RunningFailure>().having((e) => e.code, 'code', 'no_route'),
        ),
      );
    },
  );
}
