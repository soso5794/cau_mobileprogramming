import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'running_record.dart';
import 'running_record_service.dart';

class MeasuredRunData {
  const MeasuredRunData({this.records = const [], this.draft});
  final List<RunningRecord> records;
  final Map<String, dynamic>? draft;
  String encode() => jsonEncode({
    'version': 1,
    'records': records.map((r) => r.toJson()).toList(),
    'draft': draft,
  });
  factory MeasuredRunData.decode(String? raw) {
    if (raw == null) return const MeasuredRunData();
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['version'] != 1) {
      throw const FormatException('Unknown recording version');
    }
    final records = <RunningRecord>[];
    for (final item in j['records'] as List) {
      final r = RunningRecord.fromJson(Map<String, dynamic>.from(item as Map));
      if (!r.isMeasured || !r.validRoute) {
        throw const FormatException('Invalid saved measurement');
      }
      records.add(r);
    }
    return MeasuredRunData(
      records: records,
      draft: j['draft'] == null
          ? null
          : Map<String, dynamic>.from(j['draft'] as Map),
    );
  }
}

abstract interface class MeasuredRunStore {
  Future<MeasuredRunData> read(String scope);
  Future<void> write(String scope, MeasuredRunData data);
}

/// Android uses the backup-excluded running DB; web uses this browser's storage.
class DeviceMeasuredRunStore implements MeasuredRunStore {
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String _key(String scope) => 'exercise_assist_measured_runs_v1:$scope';
  @override
  Future<MeasuredRunData> read(String scope) async {
    final raw = _android
        ? await AndroidRunningRecords.channel.invokeMethod<String>(
            'measuredRead',
            {'scope': scope},
          )
        : (await SharedPreferences.getInstance()).getString(_key(scope));
    return MeasuredRunData.decode(raw);
  }

  @override
  Future<void> write(String scope, MeasuredRunData data) async {
    final payload = data.encode();
    if (_android) {
      await AndroidRunningRecords.channel.invokeMethod<void>('measuredWrite', {
        'scope': scope,
        'payload': payload,
      });
    } else if (!await (await SharedPreferences.getInstance()).setString(
      _key(scope),
      payload,
    )) {
      throw const RunningFailure('기기에 기록을 저장하지 못했어요. 저장 공간을 확인하고 다시 시도해주세요.');
    }
  }
}
