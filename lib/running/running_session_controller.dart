import 'dart:async';
import 'dart:math';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'run_location_source.dart';
import 'run_direction.dart';
import 'running_record.dart';
import 'running_record_controller.dart';

enum RunPhase { running, paused, review }

class RunSession {
  RunSession({required this.id, required this.start});
  final String id;
  final DateTime start;
  DateTime? end;
  RunPhase phase = RunPhase.paused;
  Duration active = Duration.zero;
  double meters = 0;
  int excluded = 0, segment = 0;
  final List<RunningPoint> points = [];
  RunFix? anchor;
  bool breakRoute = true;

  static bool usable(RunFix p, DateTime now) =>
      p.latitude.isFinite &&
      p.longitude.isFinite &&
      p.latitude.abs() <= 90 &&
      p.longitude.abs() <= 180 &&
      p.accuracy.isFinite &&
      p.accuracy >= 0 &&
      p.accuracy <= 30 &&
      now.difference(p.time).inMilliseconds >= 0 &&
      now.difference(p.time).inMilliseconds <= 5000;

  /// Conservative sampling rules, not a claim of certified GPS accuracy.
  bool accept(RunFix p, DateTime now) {
    if (!usable(p, now) ||
        p.time.isBefore(start) ||
        (points.isNotEmpty && !p.time.isAfter(points.last.time))) {
      excluded++;
      return false;
    }
    final previous = anchor;
    if (previous != null && !p.time.isAfter(previous.time)) {
      excluded++;
      return false;
    }
    final gap = previous == null
        ? 0.0
        : p.time.difference(previous.time).inMilliseconds / 1000;
    final jump = previous == null
        ? 0.0
        : Geolocator.distanceBetween(
            previous.latitude,
            previous.longitude,
            p.latitude,
            p.longitude,
          );
    if (!breakRoute && previous != null && gap <= 15 && jump / gap > 12) {
      excluded++;
      return false;
    }
    final newSegment = breakRoute || previous == null || gap > 15;
    anchor = p;
    if (newSegment) {
      if (points.isNotEmpty) segment++;
      breakRoute = false;
    } else {
      final last = points.last;
      final distance = Geolocator.distanceBetween(
        last.latitude,
        last.longitude,
        p.latitude,
        p.longitude,
      );
      if (distance < max(3.0, p.accuracy / 2)) return false;
      meters += distance;
    }
    points.add(RunningPoint(p.latitude, p.longitude, p.time, segment: segment));
    return true;
  }

  Map<String, dynamic> toJson(Duration elapsed, DateTime now) => {
    'id': id,
    'start': start.millisecondsSinceEpoch,
    'end': (end ?? now).millisecondsSinceEpoch,
    'phase': phase.name,
    'active': elapsed.inMilliseconds,
    'meters': meters,
    'excluded': excluded,
    'points': points.map((p) => p.toJson()).toList(),
  };
  factory RunSession.restore(Map<String, dynamic> j) {
    final s = RunSession(
      id: j['id'] as String,
      start: DateTime.fromMillisecondsSinceEpoch(
        j['start'] as int,
        isUtc: true,
      ),
    );
    s.end = DateTime.fromMillisecondsSinceEpoch(j['end'] as int, isUtc: true);
    s.active = Duration(milliseconds: j['active'] as int);
    s.meters = (j['meters'] as num).toDouble();
    s.excluded = j['excluded'] as int;
    s.points.addAll(
      (j['points'] as List).map(
        (p) => RunningPoint.fromJson(Map<String, dynamic>.from(p as Map)),
      ),
    );
    s.segment = s.points.isEmpty ? 0 : s.points.last.segment;
    s.phase = j['phase'] == 'review' ? RunPhase.review : RunPhase.paused;
    if (s.id.isEmpty ||
        !s.meters.isFinite ||
        s.meters < 0 ||
        s.active.isNegative ||
        s.active.inMilliseconds > s.end!.difference(s.start).inMilliseconds ||
        s.points.length > 20000 ||
        s.excluded < 0 ||
        s.points.any(
          (p) =>
              !p.latitude.isFinite ||
              !p.longitude.isFinite ||
              p.latitude.abs() > 90 ||
              p.longitude.abs() > 180 ||
              p.time.isBefore(s.start) ||
              p.time.isAfter(s.end!),
        ) ||
        [for (var i = 1; i < s.points.length; i++) i].any(
          (i) =>
              !s.points[i].time.isAfter(s.points[i - 1].time) ||
              s.points[i].segment < s.points[i - 1].segment,
        )) {
      throw const FormatException('Invalid running draft');
    }
    return s;
  }
  RunningRecord record(Duration elapsed, DateTime now, String title) =>
      RunningRecord(
        id: id,
        origin: '운동 Assist · 휴대폰 GPS',
        title: title,
        start: start,
        end: end ?? now,
        meters: meters,
        recordingMethod: 1,
        activeMilliseconds: elapsed.inMilliseconds,
        route: points,
      );
}

class RunningSessionController extends ChangeNotifier {
  RunningSessionController(
    this.records, {
    RunLocationSource? location,
    DateTime Function()? now,
    Duration Function()? monotonic,
  }) : location = location ?? GeolocatorRunLocationSource(),
       now = now ?? DateTime.now {
    _watch.start();
    ticks = monotonic ?? (() => _watch.elapsed);
  }
  final RunningRecordController records;
  final RunLocationSource location;
  final DateTime Function() now;
  final Stopwatch _watch = Stopwatch();
  late final Duration Function() ticks;
  RunSession? session;
  final _direction = RunDirection();
  double? get heading => _direction.degrees;
  String? error, notice;
  bool busy = false, ready = false, _disposed = false;
  bool _foreground = true;
  String? _owner;
  int _generation = 0, _streamGeneration = 0, _checkpointTicks = 0;
  Duration _startedAt = Duration.zero;
  DateTime? _lastSignal;
  StreamSubscription<RunFix>? _subscription;
  Future<void> _cancelled = Future.value();
  Timer? _timer;
  Future<bool>? _checkpoint;
  bool get hasDraft => session != null || records.draft != null;
  bool get running => session?.phase == RunPhase.running;
  Duration get elapsed =>
      (session?.active ?? Duration.zero) +
      (running ? ticks() - _startedAt : Duration.zero);
  String get paceLabel {
    final m = session?.meters ?? 0;
    if (m < 1 || elapsed.inSeconds == 0) return '— /km';
    final seconds = (elapsed.inMilliseconds / m).round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} /km';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int token) => !_disposed && token == _generation;

  Future<void> bind(String? owner, {bool isDemo = false}) async {
    if (_owner == owner && records.scope == owner && ready) return;
    if (_owner == owner && busy) return;
    final token = ++_generation;
    _owner = owner;
    _freeze();
    final previous = session;
    session = null;
    _direction.reset();
    ready = false;
    busy = true;
    error = null;
    notice = null;
    _notify();
    // Finish the old scope checkpoint before activating the next account.
    if (previous != null) {
      await records.persistDraft(previous.toJson(previous.active, now()));
    }
    if (!_current(token)) return;
    await records.bind(owner, isDemo: isDemo);
    if (!_current(token)) return;
    busy = false;
    ready = owner != null && records.measuredReady;
    _restore();
    _notify();
  }

  void _restore() {
    if (records.draft == null) return;
    try {
      session = RunSession.restore(records.draft!);
      notice =
          '중단된 기록을 복원했어요. 마지막 임시 저장 이후의 시간·거리는 포함하지 않아요. 확인 후 재개하거나 저장해주세요.';
    } catch (_) {
      error = '임시 기록을 읽지 못했어요. 기록을 버린 뒤 새로 시작할 수 있어요.';
    }
  }

  Future<void> retryLoad() async {
    if (busy) return;
    busy = true;
    _notify();
    final token = _generation;
    await records.reload();
    if (!_current(token)) return;
    ready = records.measuredReady;
    if (session == null) _restore();
    busy = false;
    _notify();
  }

  Future<void> startOrResume() async {
    if (busy ||
        !ready ||
        _owner == null ||
        session?.phase == RunPhase.review ||
        (session == null && records.draft != null)) {
      return;
    }
    final token = _generation;
    busy = true;
    error = null;
    _notify();
    try {
      await _cancelled;
      if (!_current(token)) return;
      final first = await location.prepare();
      if (!_current(token)) return;
      if (!_foreground) throw const RunningFailure('앱으로 돌아온 뒤 러닝을 다시 시작해주세요.');
      if (!RunSession.usable(first, now())) {
        throw const RunningFailure('GPS 정확도가 낮아요. 하늘이 보이는 곳에서 다시 시도해주세요.');
      }
      final s =
          session ??
          RunSession(
            id: 'measured-${now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}',
            start: first.time,
          );
      session = s;
      s.end = null;
      s.breakRoute = true;
      s.accept(first, now());
      _direction.start(first);
      s.phase = RunPhase.running;
      _startedAt = ticks();
      _lastSignal = now();
      _checkpointTicks = 0;
      notice = null;
      // A new session must be durable before collecting further positions.
      if (!await checkpoint()) {
        _freeze();
        throw const RunningFailure('임시 저장을 시작하지 못했어요. 저장 공간을 확인하고 재개해주세요.');
      }
      if (!_current(token)) return;
      final streamToken = ++_streamGeneration;
      if (!running || !_foreground) return;
      _subscription = location.watch().listen(
        (fix) {
          if (!_current(token) ||
              streamToken != _streamGeneration ||
              !running) {
            return;
          }
          final accepted = s.accept(fix, now());
          if (RunSession.usable(fix, now()) && s.anchor?.time == fix.time) {
            _lastSignal = now();
            _direction.update(fix);
          }
          if (accepted || !RunSession.usable(fix, now())) {
            notice = accepted
                ? null
                : 'GPS 정확도가 낮은 위치를 제외했어요. 정확한 위치가 수신되면 다시 반영해요.';
          } else if (s.excluded > 0) {
            notice = '중복 시각·비정상 이동 위치는 거리에서 제외해요.';
          }
          if (s.points.length >= 20000) {
            unawaited(pause(message: '경로 저장 한도에 도달했어요. 현재 기록을 종료하고 저장해주세요.'));
          }
          _notify();
        },
        onError: (Object _) {
          if (_current(token) && streamToken == _streamGeneration) {
            unawaited(
              pause(message: '위치 수신이 중단되어 일시정지했어요. GPS·권한을 확인하고 재개해주세요.'),
            );
          }
        },
        onDone: () {
          if (_current(token) && streamToken == _streamGeneration && running) {
            unawaited(pause(message: '위치 수신이 끝나 일시정지했어요. 확인 후 재개해주세요.'));
          }
        },
      );
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    } on RunningFailure catch (e) {
      if (_current(token)) {
        _freeze();
        error = e.message;
      }
    } catch (_) {
      if (_current(token)) {
        _freeze();
        error = '측정을 시작하지 못했어요. 위치 권한과 GPS를 확인하고 다시 시도해주세요.';
      }
    } finally {
      if (_current(token)) {
        busy = false;
        _notify();
      }
    }
  }

  void tick() {
    if (!running || _disposed) return;
    if (elapsed >= const Duration(hours: 6)) {
      unawaited(pause(message: '6시간 측정 한도에 도달했어요. 현재 기록을 종료하고 저장해주세요.'));
    } else if (_lastSignal != null &&
        now().difference(_lastSignal!) > const Duration(seconds: 20)) {
      unawaited(
        pause(message: '정확한 GPS 위치가 20초 넘게 수신되지 않아 일시정지했어요. 확인 후 재개해주세요.'),
      );
    } else if (++_checkpointTicks % 5 == 0 && _checkpoint == null) {
      unawaited(checkpoint());
    }
    _notify();
  }

  void _freeze() {
    if (running) {
      session!.active = elapsed;
      session!.phase = RunPhase.paused;
      session!.end = now();
    }
    session?.breakRoute = true;
    _timer?.cancel();
    _timer = null;
    _streamGeneration++;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      _cancelled = subscription.cancel().catchError((Object _) {});
    }
  }

  Future<bool> checkpoint() async {
    if (_checkpoint != null) return _checkpoint!;
    final s = session;
    if (s == null) return true;
    final token = _generation;
    final pending = records.persistDraft(s.toJson(elapsed, now()));
    _checkpoint = pending;
    final result = await pending;
    if (identical(_checkpoint, pending)) _checkpoint = null;
    if (_current(token) && !result) {
      _freeze();
      error = '임시 저장에 실패해 일시정지했어요. 기록은 현재 화면에 남아 있어요. 저장 공간을 확인해주세요.';
      _notify();
    }
    return result;
  }

  Future<void> pause({String? message}) async {
    _freeze();
    notice = message;
    _notify();
    if (_checkpoint != null) await _checkpoint;
    await checkpoint();
  }

  Future<void> finish() async {
    if (busy || session == null) return;
    _freeze();
    session!.phase = RunPhase.review;
    notice = null;
    _notify();
    if (_checkpoint != null) await _checkpoint;
    await checkpoint();
  }

  Future<RunningRecord?> save(String title) async {
    final s = session;
    if (busy || s == null || s.phase != RunPhase.review) return null;
    final clean = title.trim();
    if (clean.isEmpty || clean.length > 60) {
      error = '기록 제목을 1~60자로 입력해주세요.';
      _notify();
      return null;
    }
    final record = s.record(elapsed, now(), clean);
    if (s.meters < 10 || elapsed.inSeconds < 10 || !record.validRoute) {
      error =
          '유효한 이동 경로와 10m 이상의 거리, 10초 이상의 운동 시간이 필요해요. 재개해서 더 측정하거나 기록을 버려주세요.';
      _notify();
      return null;
    }
    final token = _generation;
    busy = true;
    error = null;
    _notify();
    if (_checkpoint != null) await _checkpoint;
    final ok = await records.saveMeasurement(record);
    if (!_current(token)) return null;
    busy = false;
    if (ok) {
      session = null;
      _direction.reset();
      notice = null;
    } else {
      error = '저장하지 못했어요. 기록은 남아 있어요. 다시 저장해주세요.';
    }
    _notify();
    return ok ? record : null;
  }

  void returnToPaused() {
    if (busy || session?.phase != RunPhase.review) return;
    session!.phase = RunPhase.paused;
    error = null;
    _notify();
    unawaited(checkpoint());
  }

  Future<bool> discard() async {
    if (busy) return false;
    _freeze();
    busy = true;
    _notify();
    final token = _generation;
    if (_checkpoint != null) await _checkpoint;
    final ok = await records.persistDraft(null);
    if (!_current(token)) return false;
    busy = false;
    if (ok) {
      session = null;
      _direction.reset();
      error = null;
      notice = null;
    } else {
      error = '임시 기록을 지우지 못했어요. 다시 시도해주세요.';
    }
    _notify();
    return ok;
  }

  Future<void> openSettings() async {
    try {
      await location.openSettings();
    } on RunningFailure catch (e) {
      error = e.message;
      _notify();
    } catch (_) {
      error = '기기 또는 브라우저 설정에서 위치 권한을 확인해주세요.';
      _notify();
    }
  }

  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (state != AppLifecycleState.resumed && (running || busy)) {
      // Permission dialogs must not collect positions while inactive.
      if (running) {
        unawaited(pause(message: '앱이 화면에서 벗어나 자동 일시정지했어요. 돌아온 뒤 재개해주세요.'));
      }
    }
  }

  @override
  void dispose() {
    _freeze();
    _disposed = true;
    _generation++;
    _watch.stop();
    super.dispose();
  }
}
