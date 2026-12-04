import 'dart:async';
import 'package:exercise_assist/running/measured_run_store.dart';
import 'package:exercise_assist/running/run_location_source.dart';
import 'package:exercise_assist/running/running_record.dart';

class MemoryMeasuredStore implements MeasuredRunStore {
  final saved = <String, String>{};
  bool fail = false;
  Completer<void>? delay;
  @override
  Future<MeasuredRunData> read(String scope) async =>
      MeasuredRunData.decode(saved[scope]);
  @override
  Future<void> write(String scope, MeasuredRunData data) async {
    if (delay != null) await delay!.future;
    if (fail) throw StateError('disk full');
    saved[scope] = data.encode();
  }
}

class FakeRunLocation implements RunLocationSource {
  FakeRunLocation(this.first);
  RunFix first;
  bool denied = false;
  Completer<RunFix>? pending;
  final fixes = StreamController<RunFix>.broadcast(sync: true);
  @override
  Future<RunFix> prepare() async {
    if (denied) throw const RunningFailure('위치 권한을 허용해주세요.');
    return pending == null ? first : pending!.future;
  }

  @override
  Stream<RunFix> watch() => fixes.stream;
  @override
  Future<void> openSettings() async {}
}
