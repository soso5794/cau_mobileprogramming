import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import 'running_record.dart';
import 'running_record_screen.dart';
import 'running_session_controller.dart';

class RunningSessionScreen extends StatefulWidget {
  const RunningSessionScreen({super.key});
  @override
  State<RunningSessionScreen> createState() => _RunningSessionScreenState();
}

class _RunningSessionScreenState extends State<RunningSessionScreen>
    with WidgetsBindingObserver {
  final _title = TextEditingController(text: '나의 러닝');
  RunningSessionController? _controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = context.read<AppState>().runningSession;
    _controller!.didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _controller?.didChangeAppLifecycleState(state);
  void _showError(RunningSessionController c) {
    if (mounted && c.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(c.error!)));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
        title: const Text('측정 중인 기록을 버릴까요?'),
        content: const Text('이 임시 기록의 시간·거리·경로가 삭제돼요. 저장된 다른 러닝 기록은 유지돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 보관'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('기록 버리기'),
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
    final current = s?.record(c.elapsed, c.now(), _title.text);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(c);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(review ? '러닝 기록 확인' : '러닝 측정'),
          leading: IconButton(
            tooltip: '홈으로',
            icon: const Icon(Icons.arrow_back),
            onPressed: c.busy ? null : () => _leave(c),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  '워치 없이 휴대폰 GPS로 측정해요.',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  '이 화면을 열어둔 동안 측정해요. 화면 잠금·다른 앱 전환·화면 나가기 시 일시정지하며, 돌아와 직접 재개할 수 있어요.',
                ),
                const SizedBox(height: 8),
                const Text(
                  '기록은 현재 계정의 기기에 보관돼요. Android는 앱 데이터, 웹은 현재 브라우저에 저장하며 다른 기기와 동기화하지 않아요.',
                ),
                if (c.busy) const LinearProgressIndicator(),
                if (c.notice != null) _Message(c.notice!),
                if (c.error != null) _Message(c.error!),
                if (app.runningRecords.measuredError != null)
                  _Message(app.runningRecords.measuredError!),
                if (!c.ready)
                  OutlinedButton(
                    onPressed: c.busy ? null : c.retryLoad,
                    child: const Text('측정 저장소 다시 불러오기'),
                  ),
                const SizedBox(height: 24),
                Semantics(
                  liveRegion: false,
                  child: Wrap(
                    spacing: 24,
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
                Text(
                  s == null
                      ? '시작하면 위치 권한과 GPS를 확인해요.'
                      : c.running
                      ? '측정 중'
                      : review
                      ? '종료 · 저장 전 확인'
                      : '일시정지',
                ),
                const Text('운동 시간·평균 페이스는 일시정지를 제외한 시간 기준이에요.'),
                if (s != null)
                  Text(
                    '오차·중복으로 제외한 위치 ${s.excluded}개 · 신호 단절·일시정지 구간은 직선으로 연결하지 않아요.',
                  ),
                const SizedBox(height: 20),
                if (review) ...[
                  TextField(
                    controller: _title,
                    key: const Key('running-title'),
                    maxLength: 60,
                    inputFormatters: [LengthLimitingTextInputFormatter(60)],
                    decoration: const InputDecoration(labelText: '기록 제목'),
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
                    label: const Text('러닝 기록 저장'),
                  ),
                  TextButton(
                    onPressed: c.busy ? null : c.returnToPaused,
                    child: const Text('측정으로 돌아가기'),
                  ),
                ] else ...[
                  FilledButton.icon(
                    key: const Key('start-running-session'),
                    onPressed: c.busy || !c.ready || c.running
                        ? null
                        : () async {
                            await c.startOrResume();
                            _showError(c);
                          },
                    icon: const Icon(Icons.play_arrow),
                    label: Text(s == null ? '러닝 시작' : '측정 재개'),
                  ),
                  if (s != null)
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (c.running)
                          OutlinedButton(
                            onPressed: c.busy ? null : () => c.pause(),
                            child: const Text('일시정지'),
                          ),
                        OutlinedButton(
                          key: const Key('finish-running-session'),
                          onPressed: c.busy ? null : c.finish,
                          child: const Text('측정 종료'),
                        ),
                      ],
                    ),
                ],
                if (c.hasDraft)
                  TextButton(
                    onPressed: c.busy ? null : () => _discard(c),
                    child: const Text('기록 버리기'),
                  ),
                if (c.error != null)
                  TextButton(
                    onPressed: c.busy ? null : c.openSettings,
                    child: const Text('위치 권한 설정 안내'),
                  ),
                const SizedBox(height: 20),
                if (current != null && current.route.length >= 2)
                  SizedBox(
                    height: 300,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: RunningRouteMap(record: current),
                    ),
                  ),
                const SizedBox(height: 16),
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
                  child: const Text('저장된 러닝 기록 · Health Connect 가져오기'),
                ),
              ],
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
      Text(label),
      Text(value, style: Theme.of(context).textTheme.headlineSmall),
    ],
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: Text(text)),
  );
}
