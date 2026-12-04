import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:exercise_assist/league/local_league.dart';
import 'package:exercise_assist/running/measured_run_store.dart';
import 'package:exercise_assist/running/run_location_source.dart';
import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/running_session_controller.dart';
import 'support/running_test_support.dart';
import 'support/measurement_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final base = DateTime.utc(2026, 12, 4, 10);
  late DateTime time;
  late Duration mono;
  late MemoryMeasuredStore store;
  late FakeRunLocation gps;
  late RunningRecordController records;
  late RunningSessionController c;
  RunFix fix(int seconds, double latitude, {double accuracy = 4}) =>
      RunFix(latitude, 127, base.add(Duration(seconds: seconds)), accuracy);
  Future<void> move(int seconds, double latitude, {double accuracy = 4}) async {
    time = base.add(Duration(seconds: seconds));
    mono = Duration(seconds: seconds);
    gps.fixes.add(fix(seconds, latitude, accuracy: accuracy));
  }

  setUp(() async {
    time = base;
    mono = Duration.zero;
    store = MemoryMeasuredStore();
    gps = FakeRunLocation(fix(0, 37.5));
    final backend = TestRunningRecords();
    records = RunningRecordController(backend, backend, measuredStore: store);
    c = RunningSessionController(
      records,
      location: gps,
      now: () => time,
      monotonic: () => mono,
    );
    await c.bind('local:a');
  });
  tearDown(() async {
    c.dispose();
    records.dispose();
    await gps.fixes.close();
  });

  test(
    'measure, pause, resume and save uses active time; no paused distance bridge',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      await c.pause();
      final firstMeters = c.session!.meters;
      expect(firstMeters, closeTo(22.24, .2));
      time = base.add(const Duration(seconds: 50));
      mono = const Duration(seconds: 50);
      gps.first = fix(50, 37.51);
      await c.startOrResume();
      await move(60, 37.5102);
      await c.finish();
      final r = await c.save('아침 러닝');
      expect(r, isNotNull);
      expect(r!.elapsed.inSeconds, 20);
      expect(r.meters, closeTo(firstMeters * 2, .2));
      expect(r.route.last.segment, 1);
      expect(r.validRoute, isTrue);
      expect(records.records.single.id, r.id);
      expect(records.draft, isNull);
      expect(runningCalendar(records.records).single.minutes, 1);
      expect(
        (await store.read('local:a')).records.single.elapsed.inSeconds,
        20,
      );
    },
  );
  test(
    'only accepted fixes change course; pause retains course and discard resets it',
    () async {
      await c.startOrResume();
      expect(c.heading, isNull);
      await move(5, 37.5001);
      expect(c.heading, closeTo(0, .01));
      time = base.add(const Duration(seconds: 6));
      gps.fixes.add(RunFix(37.50011, 127, time, 4, heading: 90, speed: 2));
      expect(c.heading, 90);
      time = base.add(const Duration(seconds: 7));
      gps.fixes.add(RunFix(37.50012, 127, time, 100, heading: 180, speed: 2));
      expect(c.heading, 90);
      gps.fixes.add(RunFix(38, 127, time, 4, heading: 180, speed: 2));
      expect(c.heading, 90);
      await c.pause();
      time = base.add(const Duration(seconds: 8));
      gps.fixes.add(RunFix(37.50012, 127, time, 4, heading: 180, speed: 2));
      expect(c.heading, 90);
      await c.discard();
      expect(c.heading, isNull);
    },
  );
  test(
    'permission denial never creates a running session and retry works',
    () async {
      gps.denied = true;
      await c.startOrResume();
      expect(c.session, isNull);
      expect(c.error, contains('권한'));
      gps.denied = false;
      await c.startOrResume();
      expect(c.running, isTrue);
    },
  );
  test('duplicate start is blocked while GPS permission is pending', () async {
    gps.pending = Completer<RunFix>();
    final pending = c.startOrResume();
    await c.startOrResume();
    expect(c.busy, isTrue);
    gps.pending!.complete(fix(0, 37.5));
    await pending;
    expect(c.session!.points, hasLength(1));
  });
  test(
    'inaccurate, stale, non-increasing and teleport fixes cannot inflate distance',
    () async {
      await c.startOrResume();
      await move(5, 37.5001);
      final before = c.session!.meters;
      await move(6, 38);
      await move(7, 37.9, accuracy: 100);
      gps.fixes.add(fix(5, 37.5001));
      gps.fixes.add(fix(0, 37.9));
      expect(c.session!.meters, before);
      expect(c.session!.excluded, 4);
      await move(10, 37.5002);
      expect(c.session!.meters, greaterThan(before));
    },
  );
  test(
    'long signal gaps start another route segment without guessed distance',
    () async {
      await c.startOrResume();
      await move(5, 37.5001);
      final before = c.session!.meters;
      await move(25, 37.6);
      expect(c.session!.meters, before);
      expect(c.session!.points.last.segment, 1);
      await move(30, 37.6001);
      expect(c.session!.meters, greaterThan(before));
    },
  );
  test(
    'background and stream error pause; timer excludes paused duration',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      c.didChangeAppLifecycleState(AppLifecycleState.paused);
      await c.checkpoint();
      expect(c.running, isFalse);
      time = base.add(const Duration(minutes: 1));
      mono = const Duration(minutes: 1);
      expect(c.elapsed.inSeconds, 10);
      c.didChangeAppLifecycleState(AppLifecycleState.resumed);
      gps.first = fix(60, 37.501);
      await c.startOrResume();
      gps.fixes.addError(StateError('GPS off'));
      await c.checkpoint();
      expect(c.running, isFalse);
      expect(c.notice, contains('수신이 중단'));
    },
  );
  test('missing accurate signals auto pause with a recovery action', () async {
    await c.startOrResume();
    time = base.add(const Duration(seconds: 21));
    mono = const Duration(seconds: 21);
    c.tick();
    await c.checkpoint();
    expect(c.running, isFalse);
    expect(c.notice, contains('20초'));
  });
  test(
    'storage failure keeps review; retry saves once and clears draft atomically',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      await c.finish();
      store.fail = true;
      expect(await c.save('기록'), isNull);
      expect(c.session!.phase, RunPhase.review);
      expect(records.records, isEmpty);
      store.fail = false;
      expect(await c.save('기록'), isNotNull);
      expect((await store.read('local:a')).records, hasLength(1));
      expect((await store.read('local:a')).draft, isNull);
    },
  );
  test(
    'failed checkpoint pauses but keeps the in-memory measurement',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      store.fail = true;
      expect(await c.checkpoint(), isFalse);
      expect(c.running, isFalse);
      expect(c.session!.meters, greaterThan(10));
      store.fail = false;
      expect(await c.checkpoint(), isTrue);
    },
  );
  test(
    'reopen restores last checkpoint paused without adding offline time',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      await c.checkpoint();
      c.dispose();
      records.dispose();
      time = base.add(const Duration(hours: 1));
      mono = const Duration(hours: 1);
      final backend = TestRunningRecords();
      records = RunningRecordController(backend, backend, measuredStore: store);
      c = RunningSessionController(
        records,
        location: gps,
        now: () => time,
        monotonic: () => mono,
      );
      await c.bind('local:a');
      expect(c.session!.phase, RunPhase.paused);
      expect(c.elapsed.inSeconds, 10);
      expect(c.notice, contains('복원'));
    },
  );
  test('account change during initial GPS fix discards late result', () async {
    gps.pending = Completer<RunFix>();
    final pending = c.startOrResume();
    await c.bind('local:b');
    gps.pending!.complete(fix(0, 37.5));
    await pending;
    expect(c.session, isNull);
    expect(records.scope, 'local:b');
    expect(store.saved['local:b'], isNull);
  });
  test(
    'account and mode changes isolate saved measurements and drafts',
    () async {
      await c.startOrResume();
      await move(10, 37.5002);
      await c.pause();
      await c.bind('server:a');
      expect(c.session, isNull);
      await c.bind('local:b');
      expect(c.session, isNull);
      await c.bind('local:a');
      expect(c.session!.meters, greaterThan(10));
      expect(await c.discard(), isTrue);
      expect(records.draft, isNull);
    },
  );
  test(
    'too short and zero-distance runs are not saved; title boundaries enforced',
    () async {
      await c.startOrResume();
      await c.finish();
      expect(await c.save('제목'), isNull);
      expect(c.error, contains('10m'));
      expect(records.records, isEmpty);
      expect(await c.save(' '), isNull);
      expect(c.error, contains('1~60'));
      expect(await c.save('긴' * 61), isNull);
    },
  );
  test(
    'damaged storage blocks new measurements and does not overwrite data',
    () async {
      await c.bind('local:broken');
      store.saved['local:damaged'] = '{broken';
      await c.bind('local:damaged');
      expect(c.ready, isFalse);
      await c.startOrResume();
      expect(c.session, isNull);
      expect(store.saved['local:damaged'], '{broken');
    },
  );
  test(
    'browser store round trip persists and isolates accounts without native plugin',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues({});
      final device = DeviceMeasuredRunStore();
      await device.write(
        'local:a',
        const MeasuredRunData(draft: {'probe': true}),
      );
      expect((await device.read('local:a')).draft, {'probe': true});
      expect((await device.read('server:a')).draft, isNull);
    },
  );
}
