import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'running_record.dart';

enum RunningAvailability { available, updateRequired, unsupported }

abstract interface class RunningRecordService {
  Future<void> activate(String? scope);
  Future<RunningAvailability> availability();
  Future<bool> requestReadPermission();
  Future<List<RunningRecord>> candidates();

  /// Reads the original session again, obtains route consent, and atomically
  /// validates and saves it on the device. No writable metrics cross this API.
  Future<void> importRecord(String scope, String id);
  Future<void> openSettings();
}

abstract interface class RunningRecordStore {
  Future<List<RunningRecord>> list(String scope);
  Future<RunningRecord?> detail(String scope, String id);
}

class AndroidRunningRecords
    implements RunningRecordService, RunningRecordStore {
  static const channel = MethodChannel('exercise_assist/running_records');
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      throw RunningFailure(
        e.message ?? '러닝 기록을 처리하지 못했어요. 다시 시도해주세요.',
        code: e.code,
      );
    } on MissingPluginException {
      throw const RunningFailure(
        'Android 앱을 다시 설치한 뒤 시도해주세요.',
        code: 'unsupported',
      );
    }
  }

  @override
  Future<void> activate(String? scope) async {
    if (supported) await _call<void>('activate', {'scope': scope});
  }

  @override
  Future<RunningAvailability> availability() async {
    if (!supported) return RunningAvailability.unsupported;
    return switch (await _call<String>('availability')) {
      'available' => RunningAvailability.available,
      'update' => RunningAvailability.updateRequired,
      _ => RunningAvailability.unsupported,
    };
  }

  @override
  Future<bool> requestReadPermission() async =>
      await _call<bool>('permissions') ?? false;
  @override
  Future<List<RunningRecord>> candidates() async =>
      _decode(await _call<List<dynamic>>('candidates'));
  @override
  Future<void> importRecord(String scope, String id) async {
    await _call<void>('import', {'scope': scope, 'id': id});
  }

  @override
  Future<void> openSettings() async {
    await _call<void>('settings');
  }

  @override
  Future<List<RunningRecord>> list(String scope) async => supported
      ? _decode(await _call<List<dynamic>>('list', {'scope': scope}))
      : [];
  @override
  Future<RunningRecord?> detail(String scope, String id) async {
    if (!supported) return null;
    final j = await _call<Map<dynamic, dynamic>>('detail', {
      'scope': scope,
      'id': id,
    });
    return j == null
        ? null
        : RunningRecord.fromJson(Map<String, dynamic>.from(j));
  }

  List<RunningRecord> _decode(List<dynamic>? raw) {
    final records = <RunningRecord>[];
    for (final j in raw ?? []) {
      try {
        final r = RunningRecord.fromJson(Map<String, dynamic>.from(j as Map));
        if (r.validSummary) records.add(r);
      } catch (_) {
        /* One damaged entry must not hide other records. */
      }
    }
    return records;
  }
}
