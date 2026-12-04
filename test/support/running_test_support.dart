import 'dart:async';
import 'package:exercise_assist/running/running_record.dart';
import 'package:exercise_assist/running/running_record_service.dart';

RunningRecord sampleRun({
  String id = 'run',
  double meters = 5000,
  String? title,
  int method = 1,
  bool gps = true,
}) {
  final start = DateTime.utc(2026, 12, 1, 10);
  return RunningRecord(
    id: id,
    origin: 'test.app',
    title: title ?? '야외 러닝',
    start: start,
    end: start.add(const Duration(seconds: 1590)),
    meters: meters,
    recordingMethod: method,
    route: gps
        ? [
            RunningPoint(37.5, 127, start),
            RunningPoint(37.51, 127.01, start.add(const Duration(minutes: 26))),
          ]
        : [],
  );
}

class TestRunningRecords implements RunningRecordService, RunningRecordStore {
  String? scope;
  final saved = <String, Map<String, RunningRecord>>{};
  List<RunningRecord> available = [sampleRun()];
  RunningAvailability status = RunningAvailability.available;
  bool granted = true, routeGranted = true, failSave = false, failLoad = false;
  Completer<void>? delayed;
  @override
  Future<void> activate(String? value) async {
    scope = value;
  }

  @override
  Future<RunningAvailability> availability() async => status;
  @override
  Future<bool> requestReadPermission() async => granted;
  @override
  Future<List<RunningRecord>> candidates() async =>
      available.where((r) => r.validSummary && r.validRoute).toList();
  @override
  Future<void> importRecord(String owner, String id) async {
    if (delayed != null) await delayed!.future;
    if (owner != scope) throw const RunningFailure('계정이 바뀌었어요.');
    if (!routeGranted) {
      throw const RunningFailure('GPS 경로 접근을 허용하지 않아 저장하지 않았어요.');
    }
    if (failSave) throw const RunningFailure('기록을 저장하지 못했어요.');
    final r = available.firstWhere((r) => r.id == id);
    if (!r.validRoute) throw const RunningFailure('GPS 경로가 없어요.');
    (saved[owner] ??= {})[id] = r;
  }

  @override
  Future<List<RunningRecord>> list(String owner) async {
    if (failLoad) throw const RunningFailure('기록을 읽지 못했어요.');
    return saved[owner]?.values.toList() ?? [];
  }

  @override
  Future<RunningRecord?> detail(String owner, String id) async =>
      saved[owner]?[id];
  @override
  Future<void> openSettings() async {}
}
