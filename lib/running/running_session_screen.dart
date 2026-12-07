import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import 'running_record.dart';
import 'running_session_controller.dart';
import 'running_session_map.dart';
import 'run_location_source.dart';
import 'facing_direction_source.dart';

class RunningSessionScreen extends StatefulWidget {
  const RunningSessionScreen({super.key});
  static TileProvider? tileProvider;
  static FacingDirectionSource? facingDirectionSource;
  @override
  State<RunningSessionScreen> createState() => _RunningSessionScreenState();
}

class _RunningSessionScreenState extends State<RunningSessionScreen>
    with WidgetsBindingObserver {
  final _title = TextEditingController(text: '나의 러닝');
  RunningSessionController? _controller;
  RunFix? _preview;
  bool _locating = false;
  bool _northUp = false;
  final FacingDirectionSource _facingSource =
      RunningSessionScreen.facingDirectionSource ??
      const PlatformFacingDirectionSource();
  StreamSubscription<double?>? _facingSubscription;
  Timer? _facingExpiry;
  double? _facingHeading;
  int _facingGeneration = 0;
  String? _locationError;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = _controller == null;
    _controller = context.read<AppState>().runningSession;
    _controller!.didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
    if (first) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          await _locate();
          if (mounted) unawaited(_startFacing());
        }
      });
    }
  }

  Future<void> _startFacing({bool requestPermission = false}) async {
    final token = ++_facingGeneration;
    _facingExpiry?.cancel();
    if (mounted) setState(() => _facingHeading = null);
    final fix = _controller?.session?.anchor ?? _preview;
    try {
      final stream = _facingSource.watch(
        requestPermission: requestPermission,
        latitude: fix?.latitude,
        longitude: fix?.longitude,
      );
      await _facingSubscription?.cancel();
      if (!mounted || token != _facingGeneration) return;
      _facingSubscription = stream.listen(
        (bearing) {
          if (!mounted || token != _facingGeneration) return;
          _facingExpiry?.cancel();
          setState(
            () => _facingHeading =
                bearing != null &&
                    bearing.isFinite &&
                    bearing >= 0 &&
                    bearing < 360
                ? bearing
                : null,
          );
          _facingExpiry = Timer(const Duration(seconds: 5), () {
            if (mounted && token == _facingGeneration) {
              setState(() => _facingHeading = null);
            }
          });
        },
        onError: (Object _) {
          if (mounted && token == _facingGeneration) {
            setState(() => _facingHeading = null);
          }
        },
        onDone: () {
          if (mounted && token == _facingGeneration) {
            setState(() => _facingHeading = null);
          }
        },
      );
    } catch (_) {
      if (mounted && token == _facingGeneration) {
        setState(() => _facingHeading = null);
      }
    }
  }

  Future<void> _locate() async {
    final c = _controller!;
    if (_locating || c.running || c.busy) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final fix = await c.location.prepare();
      if (!RunSession.usable(fix, c.now())) {
        throw const RunningFailure('GPS 정확도가 낮아요. 야외에서 내 위치 버튼을 눌러 다시 확인해주세요.');
      }
      if (mounted) {
        setState(() => _preview = fix);
      }
    } on RunningFailure catch (e) {
      if (mounted) setState(() => _locationError = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _locationError = '현재 위치를 확인하지 못했어요. 내 위치 버튼으로 다시 시도해주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Widget _layout(RunningSessionController c, Widget panel) {
    final s = c.session;
    final anchor = s?.anchor;
    final fix =
        anchor != null &&
            (_preview == null || !anchor.time.isBefore(_preview!.time))
        ? anchor
        : _preview;
    final last = s?.points.lastOrNull;
    final position = fix != null
        ? LatLng(fix.latitude, fix.longitude)
        : last == null
        ? null
        : LatLng(last.latitude, last.longitude);
    final map = RunningSessionMap(
      position: position,
      heading: c.heading,
      facingHeading: _facingHeading,
      northUp: _northUp,
      onToggleOrientation: () {
        setState(() => _northUp = !_northUp);
        unawaited(_startFacing(requestPermission: true));
      },
      points: s?.points ?? const [],
      live:
          c.running ||
          (s == null &&
              fix != null &&
              c.now().difference(fix.time).inSeconds < 20),
      locating: _locating,
      onLocate: _locate,
      tileProvider: RunningSessionScreen.tileProvider,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > constraints.maxHeight) {
          return Row(
            children: [
              Expanded(flex: 6, child: map),
              Expanded(flex: 5, child: panel),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: map),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * .43,
              ),
              child: panel,
            ),
          ],
        );
      },
    );
  }

  void _showInfo(RunningSessionController c) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                '휴대폰 GPS 러닝',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const AppText(
                '이 화면을 열어둔 동안 측정해요. 화면 잠금·다른 앱 전환·화면 나가기 시 일시정지하며, 돌아와 직접 재개할 수 있어요.',
              ),
              const SizedBox(height: 12),
              const AppText(
                '기록은 현재 계정의 기기에 보관돼요. Android는 앱 데이터, 웹은 현재 브라우저에 저장하며 다른 기기와 동기화하지 않아요.',
              ),
              const SizedBox(height: 12),
              const AppText(
                '운동 시간·평균 페이스는 일시정지를 제외한 시간 기준이에요. 신호 단절·일시정지 구간은 직선으로 연결하지 않아요. 회색 점은 마지막으로 확인한 위치예요.',
              ),
              const SizedBox(height: 12),
              const AppText(
                '나침반 버튼으로 진행 방향·정북 고정을 전환해요. 이동 방향을 확인하기 전에는 북쪽을 위로 표시해요. 지도를 직접 조작하면 마지막 조작 후 5초 뒤 내 위치로 복귀해요.',
              ),
              const SizedBox(height: 12),
              const AppText(
                '위치 점의 부채꼴은 휴대폰 화면 위쪽이 향하는 방향이에요. 멈춰 있어도 회전하며 GPS 이동 방향과 다를 수 있어요. 방향 센서가 없거나 신호를 읽지 못하면 숨겨요. 웹에서 표시되지 않으면 나침반 버튼을 눌러 센서 권한을 허용해주세요.',
              ),
              if (c.session != null)
                AppText('오차·중복으로 제외한 위치 ${c.session!.excluded}개'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller?.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      unawaited(_startFacing());
    } else {
      _facingGeneration++;
      _facingExpiry?.cancel();
      unawaited(_facingSubscription?.cancel());
      _facingSubscription = null;
      if (mounted) setState(() => _facingHeading = null);
    }
  }

  void _showError(RunningSessionController c) {
    if (mounted && c.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: AppText(c.error!)));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _facingGeneration++;
    _facingExpiry?.cancel();
    unawaited(_facingSubscription?.cancel());
    final c = _controller;
    scheduleMicrotask(() {
      if (c?.running == true) {
        unawaited(c!.pause(message: '측정 화면이 닫혀 일시정지했어요. 다시 열어 재개해주세요.'));
      }
    });
    _title.dispose();
    super.dispose();
  }

  Future<void> _leave(RunningSessionController c) async {
    if (c.busy) return;
    if (c.running) {
      await c.pause(message: '화면을 나가 일시정지했어요. 홈에서 다시 열어 재개할 수 있어요.');
    }
    if (mounted) context.go(AppRoutes.sports);
  }

  Future<void> _discard(RunningSessionController c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('측정 중인 기록을 버릴까요?'),
        content: const AppText('이 임시 기록의 시간·거리·경로가 삭제돼요. 저장된 다른 러닝 기록은 유지돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('계속 보관'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('기록 버리기'),
          ),
        ],
      ),
    );
    if (yes == true) await c.discard();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.runningSession;
    final s = c.session;
    final review = s?.phase == RunPhase.review;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(c);
      },
      child: Scaffold(
        appBar: AppBar(
          title: AppText(review ? '러닝 기록 확인' : '러닝 측정'),
          leading: IconButton(
            tooltip: context.tr('홈으로'),
            icon: const Icon(Icons.arrow_back),
            onPressed: c.busy ? null : () => _leave(c),
          ),
          actions: [
            IconButton(
              tooltip: context.tr('측정 안내'),
              onPressed: () => _showInfo(c),
              icon: const Icon(Icons.info_outline),
            ),
          ],
        ),
        body: _layout(
          c,
          Material(
            elevation: 8,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (c.busy) const LinearProgressIndicator(),
                    if (_locating) const AppText('현재 위치를 확인하고 있어요…'),
                    if (_locationError != null && c.error == null)
                      _Message(_locationError!),
                    if (c.notice != null) _Message(c.notice!),
                    if (c.error != null) _Message(c.error!),
                    if (app.runningRecords.measuredError != null)
                      _Message(app.runningRecords.measuredError!),
                    if (!c.ready)
                      OutlinedButton(
                        onPressed: c.busy ? null : c.retryLoad,
                        child: const AppText('측정 저장소 다시 불러오기'),
                      ),
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: false,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          _Metric(
                            '운동 시간',
                            formatRunningDuration(c.elapsed.inSeconds),
                          ),
                          _Metric(
                            '거리',
                            '${((s?.meters ?? 0) / 1000).toStringAsFixed(2)} km',
                          ),
                          _Metric('평균 페이스', c.paceLabel),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppText(
                      s == null
                          ? '준비 · GPS 위치를 확인하고 시작해요.'
                          : c.running
                          ? '측정 중'
                          : review
                          ? '종료 · 저장 전 확인'
                          : '일시정지',
                    ),
                    const SizedBox(height: 12),
                    if (review) ...[
                      TextField(
                        controller: _title,
                        key: const Key('running-title'),
                        maxLength: 60,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        decoration: InputDecoration(
                          labelText: context.tr('기록 제목'),
                        ),
                      ),
                      FilledButton.icon(
                        key: const Key('save-running-session'),
                        onPressed: c.busy
                            ? null
                            : () async {
                                final record = await c.save(_title.text);
                                if (record == null) _showError(c);
                                if (record != null && context.mounted) {
                                  context.go(
                                    '${AppRoutes.runningRecords}/${Uri.encodeComponent(record.id)}',
                                  );
                                }
                              },
                        icon: const Icon(Icons.save_outlined),
                        label: const AppText('러닝 기록 저장'),
                      ),
                      TextButton(
                        onPressed: c.busy ? null : c.returnToPaused,
                        child: const AppText('측정으로 돌아가기'),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filled(
                            key: Key(
                              c.running
                                  ? 'pause-running-session'
                                  : 'start-running-session',
                            ),
                            tooltip: context.tr(
                              c.running
                                  ? '일시정지'
                                  : s == null
                                  ? '러닝 시작'
                                  : '측정 재개',
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFFC4C02),
                              foregroundColor: Colors.white,
                              fixedSize: const Size(80, 80),
                              shape: const CircleBorder(),
                            ),
                            iconSize: 40,
                            onPressed: c.busy || !c.ready || _locating
                                ? null
                                : () async {
                                    if (c.running) {
                                      await c.pause();
                                    } else {
                                      setState(() => _locationError = null);
                                      await c.startOrResume();
                                      _showError(c);
                                    }
                                  },
                            icon: Icon(
                              c.running ? Icons.pause : Icons.play_arrow,
                            ),
                          ),
                          if (s != null) ...[
                            const SizedBox(width: 24),
                            IconButton.filled(
                              key: const Key('finish-running-session'),
                              tooltip: context.tr('측정 종료'),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFF202124),
                                foregroundColor: Colors.white,
                                fixedSize: const Size(80, 80),
                                shape: const CircleBorder(),
                              ),
                              iconSize: 36,
                              onPressed: c.busy ? null : c.finish,
                              icon: const Icon(Icons.stop_rounded),
                            ),
                          ],
                        ],
                      ),
                    ],
                    if (c.hasDraft)
                      TextButton(
                        onPressed: c.busy ? null : () => _discard(c),
                        child: const AppText('기록 버리기'),
                      ),
                    if (c.error != null || _locationError != null)
                      TextButton(
                        onPressed: c.busy ? null : c.openSettings,
                        child: const AppText('위치 권한 설정 안내'),
                      ),
                    TextButton(
                      onPressed: c.busy
                          ? null
                          : () async {
                              if (c.running) {
                                await c.pause(
                                  message: '기록 목록을 열어 일시정지했어요. 돌아와 재개해주세요.',
                                );
                              }
                              if (context.mounted) {
                                context.go(AppRoutes.runningRecords);
                              }
                            },
                      child: const AppText('저장된 러닝 기록 · Health Connect 가져오기'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppText(label),
      AppText(value, style: Theme.of(context).textTheme.headlineSmall),
    ],
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: AppText(text)),
  );
}
