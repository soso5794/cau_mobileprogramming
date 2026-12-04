import 'package:flutter/foundation.dart';
import 'running_record.dart';
import 'running_record_service.dart';

class RunningRecordController extends ChangeNotifier {
  RunningRecordController(this.service, this.store, {this.demoSamples});
  final List<RunningRecord> Function()? demoSamples;
  List<RunningRecord> _examples = [];
  bool _isDemo = false;
  final RunningRecordService service;
  final RunningRecordStore store;
  String? scope, error;
  bool busy = false, _disposed = false;
  bool retryImport = false;
  bool get canOpenSettings => _settings;
  bool _settings = false;
  int _generation = 0;
  List<RunningRecord> records = [], candidates = [];
  Future<void> bind(String? next, {bool isDemo = false}) async {
    if (scope == next && _isDemo == isDemo) return;
    final generation = ++_generation;
    scope = next;
    _isDemo = isDemo;
    _examples = next != null && isDemo ? demoSamples?.call() ?? [] : [];
    records = [..._examples];
    candidates = [];
    error = null;
    busy = false;
    retryImport = false;
    _settings = false;
    _notify();
    try {
      await service.activate(next);
      if (next != null && _current(generation)) await reload();
    } catch (_) {
      if (_current(generation)) {
        error = '기록 저장소를 열지 못했어요. 다시 시도해주세요.';
        _notify();
      }
    }
  }

  List<RunningRecord> _withExamples(List<RunningRecord> loaded) => [
    ...loaded.where((r) => !_examples.any((e) => e.id == r.id)),
    ..._examples,
  ]..sort((a, b) => b.start.compareTo(a.start));

  bool _current(int n) => !_disposed && n == _generation;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<T?> _run<T>(
    Future<T> Function(String owner, int generation) action,
  ) async {
    if (busy || scope == null || _disposed) return null;
    final owner = scope!, generation = _generation;
    busy = true;
    error = null;
    _settings = false;
    _notify();
    try {
      return await action(owner, generation);
    } on RunningFailure catch (e) {
      if (_current(generation)) {
        error = e.message;
        _settings = ['permission', 'update'].contains(e.code);
      }
    } catch (_) {
      if (_current(generation)) error = '기록을 읽거나 저장하지 못했어요. 다시 시도해주세요.';
    } finally {
      if (_current(generation)) {
        busy = false;
        _notify();
      }
    }
    return null;
  }

  Future<void> reload() async {
    if (!busy) retryImport = false;
    await _run<void>((owner, generation) async {
      final loaded = await store.list(owner);
      if (_current(generation)) records = _withExamples(loaded);
    });
  }

  Future<bool> findCandidates() async {
    if (!busy) retryImport = true;
    return await _run<bool>((owner, generation) async {
          final available = await service.availability();
          if (!_current(generation)) return false;
          if (available != RunningAvailability.available) {
            throw RunningFailure(
              available == RunningAvailability.updateRequired
                  ? 'Health Connect를 설치하거나 업데이트해주세요.'
                  : '기록 가져오기는 Health Connect를 지원하는 Android 앱에서 사용할 수 있어요.',
              code: available == RunningAvailability.updateRequired
                  ? 'update'
                  : 'unsupported',
            );
          }
          final granted = await service.requestReadPermission();
          if (!_current(generation)) return false;
          if (!granted) {
            throw const RunningFailure(
              '운동과 거리 읽기 권한이 필요해요. 설정에서 허용한 뒤 다시 시도해주세요.',
              code: 'permission',
            );
          }
          final found = await service.candidates();
          if (!_current(generation)) return false;
          candidates = found.where((r) => r.validSummary).toList();
          return true;
        }) ??
        false;
  }

  Future<bool> importRecord(String id) async =>
      await _run<bool>((owner, generation) async {
        await service.importRecord(owner, id);
        if (!_current(generation)) return false;
        final loaded = await store.list(owner);
        if (!_current(generation)) return false;
        records = _withExamples(loaded);
        return true;
      }) ??
      false;
  Future<RunningRecord?> detail(String id) async =>
      _run<RunningRecord?>((owner, generation) async {
        final example = _examples.where((r) => r.id == id).firstOrNull;
        if (example != null) return example;
        final r = await store.detail(owner, id);
        return _current(generation) && r?.validRoute == true ? r : null;
      });
  Future<void> openSettings() async {
    await _run<void>((_, _) => service.openSettings());
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
