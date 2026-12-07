import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import 'workout_qr_session.dart';
import 'workout_qr_ticket.dart';
import 'workout_tier.dart';
import '../ranking/ranking_data.dart';
import '../design/app_section_switcher.dart';

class QrAttendanceScreen extends StatelessWidget {
  const QrAttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Builder(
        builder: (context) {
          final controller = DefaultTabController.of(context);
          return Scaffold(
            appBar: AppBar(
              title: const AppText('QR 운동 인증'),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(72),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) => AppSectionSwitcher(
                      selectedIndex: controller.index,
                      onSelected: (index) => controller.animateTo(index),
                      options: const [
                        SectionTabOption(
                          label: 'QR 발급',
                          icon: Icons.qr_code_2_rounded,
                        ),
                        SectionTabOption(
                          label: 'QR 스캔',
                          icon: Icons.qr_code_scanner_rounded,
                        ),
                        SectionTabOption(
                          label: '인증 내역',
                          icon: Icons.history_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            body: const TabBarView(
              children: [_IssueQrTab(), _ScanQrTab(), _QrHistoryTab()],
            ),
          );
        },
      ),
    );
  }
}

class _IssueQrTab extends StatefulWidget {
  const _IssueQrTab();

  @override
  State<_IssueQrTab> createState() => _IssueQrTabState();
}

class _IssueQrTabState extends State<_IssueQrTab> {
  WorkoutQrSession? _issued;
  bool _creating = false;

  void _openTicket(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) {
          final members = context.watch<AppState>().members;
          final session = members.operations.workoutSessions
              .where((q) => q.id == id && q.hostId == members.profile?.id)
              .firstOrNull;
          return Scaffold(
            appBar: AppBar(title: const AppText('운동 인증 티켓')),
            body: SafeArea(
              child: session == null
                  ? const Center(child: AppText('이 티켓을 확인할 수 없어요.'))
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 500),
                        child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [WorkoutQrTicket(session: session)],
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    if (profile == null) return const SizedBox.shrink();
    final previous =
        app.members.operations.workoutSessions
            .where((session) => session.hostId == profile.id)
            .toList()
          ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    final session =
        previous.where((q) => q.id == _issued?.id).firstOrNull ??
        (previous.isEmpty ? null : previous.first);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        AppText(
          'QR을 발급하는 것만으로는 경험치가 지급되지 않아요.',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        AppText(
          '참가자가 QR을 스캔하고 참가 인증을 완료하면 참가자와 주최자에게 각각 경험치가 지급돼요. 중복 인증은 인정되지 않아요.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _creating
              ? null
              : () async {
                  final draft = await showDialog<WorkoutQrSession>(
                    context: context,
                    builder: (_) => _CreateQrSessionDialog(
                      hostId: profile.id,
                      nickname: profile.nickname,
                      defaultPlace:
                          profile.common['place'] ??
                          profile.common['region'] ??
                          '',
                    ),
                  );
                  if (draft == null || !mounted || !context.mounted) return;
                  setState(() => _creating = true);
                  final success = await context
                      .read<AppState>()
                      .members
                      .createWorkoutQrSession(draft);
                  if (!mounted || !context.mounted) return;
                  setState(() {
                    _creating = false;
                    if (success) {
                      _issued = context
                          .read<AppState>()
                          .members
                          .operations
                          .workoutSessions
                          .firstWhere((q) => q.id == draft.id);
                    }
                  });
                  if (success) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: AppText(
                          'QR 발급 완료 · 참가자가 스캔해 인증하면 주최자도 XP를 받아요.',
                        ),
                      ),
                    );
                    if (_issued != null) _openTicket(_issued!.id);
                  } else {
                    final error =
                        context.read<AppState>().members.error ??
                        'QR을 발급하지 못했어요.';
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: AppText(error)));
                  }
                },
          icon: _creating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_circle_outline_rounded),
          label: AppText(_creating ? 'QR 발급 중...' : '완료한 운동의 QR 발급'),
        ),
        const SizedBox(height: 16),
        if (previous.isNotEmpty) ...[
          AppText(
            '발급한 운동 티켓',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          for (final q in previous)
            Card(
              child: ListTile(
                key: ValueKey('qr-ticket-${q.id}'),
                leading: const Icon(Icons.confirmation_number_outlined),
                title: AppText('${q.sport} · ${q.teamName}'),
                subtitle: AppText(
                  '${q.matchAt.month}.${q.matchAt.day} · ${q.place}',
                ),
                trailing: Icon(
                  q.id == session?.id
                      ? Icons.check_circle
                      : Icons.chevron_right,
                ),
                selected: q.id == session?.id,
                onTap: () {
                  setState(() => _issued = q);
                  _openTicket(q.id);
                },
              ),
            ),
          const SizedBox(height: 12),
        ],
        if (session == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Icon(
                    Icons.qr_code_2_rounded,
                    size: 54,
                    color: scheme.outline,
                  ),
                  const SizedBox(height: 10),
                  const AppText('아직 발급한 운동 인증 QR이 없어요.'),
                  const SizedBox(height: 4),
                  AppText(
                    '경기 결과를 입력하면 QR이 생성돼요.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openTicket(session.id),
                    icon: const Icon(Icons.qr_code_2),
                    label: const AppText('선택한 운동 티켓 열기'),
                  ),
                  if (app.members.sharedMode &&
                      profile.isDemo &&
                      session.hostId == profile.id &&
                      session.attendeeIds.isEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer.withValues(
                          alpha: 0.45,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const AppText(
                        'DEMO 시연용 기능입니다. 실제 참가자가 스캔한 기록이 아닌 가상 참가 인증으로 주최자의 XP·티어 반영 흐름을 확인합니다.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _creating
                          ? null
                          : () async {
                              setState(() => _creating = true);
                              final members = context.read<AppState>().members;
                              final success = await members
                                  .simulateDemoQrAttendance(session);
                              if (!mounted || !context.mounted) return;
                              final refreshed = members
                                  .operations
                                  .workoutSessions
                                  .where((q) => q.id == session.id)
                                  .firstOrNull;
                              setState(() {
                                _creating = false;
                                if (success && refreshed != null) {
                                  _issued = refreshed;
                                }
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: AppText(
                                    success
                                        ? 'DEMO 가상 참가 인증 완료 · 경험치가 1회 반영됐어요.'
                                        : members.error ?? '시뮬레이션에 실패했어요.',
                                  ),
                                ),
                              );
                            },
                      icon: _creating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.science_outlined),
                      label: AppText(
                        _creating ? '시뮬레이션 중...' : 'DEMO 가상 참가 인증 시뮬레이션',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        const _PrototypeNotice(),
      ],
    );
  }
}

class _CreateQrSessionDialog extends StatefulWidget {
  const _CreateQrSessionDialog({
    required this.hostId,
    required this.nickname,
    required this.defaultPlace,
  });
  final String hostId;
  final String nickname;
  final String defaultPlace;

  @override
  State<_CreateQrSessionDialog> createState() => _CreateQrSessionDialogState();
}

class _CreateQrSessionDialogState extends State<_CreateQrSessionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _team = TextEditingController(text: '${widget.nickname} 팀');
  final _opponent = TextEditingController(text: '상대 팀');
  late final _place = TextEditingController(text: widget.defaultPlace);
  final _teamScore = TextEditingController(text: '10');
  final _opponentScore = TextEditingController(text: '8');
  final _runningTime = TextEditingController(text: '00:30:00');
  String _sport = '농구';
  RunningDistance _distance = RunningDistance.five;
  String? _error;

  @override
  void dispose() {
    _team.dispose();
    _opponent.dispose();
    _place.dispose();
    _teamScore.dispose();
    _opponentScore.dispose();
    _runningTime.dispose();
    super.dispose();
  }

  int? _durationSeconds(String value) {
    final parts = value.trim().split(':');
    if (parts.length != 3 || parts.any((part) => int.tryParse(part) == null)) {
      return null;
    }
    final hours = int.parse(parts[0]);
    final minutes = int.parse(parts[1]);
    final seconds = int.parse(parts[2]);
    if (hours > 23 || minutes > 59 || seconds > 59) return null;
    final total = hours * 3600 + minutes * 60 + seconds;
    return total > 0 && total <= 86399 ? total : null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final random = Random.secure().nextInt(999999).toString().padLeft(6, '0');
    final session = WorkoutQrSession(
      id: 'match-${now.microsecondsSinceEpoch}-$random',
      sport: _sport,
      teamName: _team.text.trim(),
      opponentName: _opponent.text.trim(),
      place: _place.text.trim(),
      hostId: widget.hostId,
      matchAt: now,
      issuedAt: now,
      teamScore: _sport == '런닝' ? null : int.tryParse(_teamScore.text.trim()),
      opponentScore: _sport == '런닝'
          ? null
          : int.tryParse(_opponentScore.text.trim()),
      distance: _sport == '런닝' ? _distance : null,
      seconds: _sport == '런닝' ? _durationSeconds(_runningTime.text) : null,
      attendeeIds: const [],
    );
    final issue = session.validateForIssue(now: now);
    if (issue != null) {
      setState(() => _error = issue);
      return;
    }
    Navigator.pop(context, session);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('운동 결과 입력'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _sport,
                  decoration: InputDecoration(labelText: context.tr('운동 종목')),
                  items: const [
                    DropdownMenuItem(value: '농구', child: AppText('농구')),
                    DropdownMenuItem(value: '축구', child: AppText('축구')),
                    DropdownMenuItem(value: '런닝', child: AppText('런닝')),
                  ],
                  onChanged: (value) => setState(() => _sport = value ?? '농구'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  errorBuilder: (context, error) => AppText(error),
                  controller: _team,
                  decoration: InputDecoration(
                    labelText: context.tr('내 팀 / 러닝 크루 이름'),
                  ),
                  maxLength: 30,
                  validator: (value) =>
                      (value?.trim().length ?? 0) < 2 ? '2자 이상 입력해주세요.' : null,
                ),
                TextFormField(
                  errorBuilder: (context, error) => AppText(error),
                  controller: _opponent,
                  decoration: InputDecoration(
                    labelText: context.tr('상대 팀 / 활동 이름'),
                  ),
                  maxLength: 30,
                  validator: (value) =>
                      (value?.trim().length ?? 0) < 2 ? '2자 이상 입력해주세요.' : null,
                ),
                TextFormField(
                  errorBuilder: (context, error) => AppText(error),
                  controller: _place,
                  decoration: InputDecoration(labelText: context.tr('운동 장소')),
                  maxLength: 100,
                  validator: (value) =>
                      (value?.trim().isEmpty ?? true) ? '운동 장소를 입력해주세요.' : null,
                ),
                if (_sport != '런닝') ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          errorBuilder: (context, error) => AppText(error),
                          controller: _teamScore,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: context.tr('내 팀 점수'),
                          ),
                          validator: (value) => _validScore(value),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: AppText(':'),
                      ),
                      Expanded(
                        child: TextFormField(
                          errorBuilder: (context, error) => AppText(error),
                          controller: _opponentScore,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: context.tr('상대 점수'),
                          ),
                          validator: (value) => _validScore(value),
                        ),
                      ),
                    ],
                  ),
                  if (_sport == '농구')
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AppText(
                          '경기 결과에 따라 티어 경험치 보너스가 달라져요.',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                    ),
                ] else ...[
                  DropdownButtonFormField<RunningDistance>(
                    initialValue: _distance,
                    decoration: InputDecoration(labelText: context.tr('러닝 거리')),
                    items: [
                      for (final distance in RunningDistance.values)
                        DropdownMenuItem(
                          value: distance,
                          child: AppText(distance.label),
                        ),
                    ],
                    onChanged: (value) => setState(
                      () => _distance = value ?? RunningDistance.five,
                    ),
                  ),
                  TextFormField(
                    errorBuilder: (context, error) => AppText(error),
                    controller: _runningTime,
                    decoration: InputDecoration(
                      labelText: context.tr('완주 시간'),
                      hintText: context.tr('HH:MM:SS'),
                    ),
                    validator: (value) => _durationSeconds(value ?? '') == null
                        ? '00:30:00 형식으로 입력해주세요.'
                        : null,
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AppText(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const AppText('취소'),
        ),
        FilledButton(onPressed: _submit, child: const AppText('QR 발급')),
      ],
    );
  }

  String? _validScore(String? value) {
    final score = int.tryParse(value?.trim() ?? '');
    return score == null || score < 0 || score > 999
        ? '0~999 사이의 점수를 입력해주세요.'
        : null;
  }
}

class _ScanQrTab extends StatefulWidget {
  const _ScanQrTab();

  @override
  State<_ScanQrTab> createState() => _ScanQrTabState();
}

class _ScanQrTabState extends State<_ScanQrTab> {
  bool _processing = false;
  String? _status;
  String? _lastHandledValue;

  Future<void> _handleRawValue(String raw) async {
    if (_processing || raw == _lastHandledValue) return;
    setState(() {
      _processing = true;
      _status = null;
    });
    try {
      final session = WorkoutQrSession.fromQrPayload(raw);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const AppText('운동 인증 확인'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                '${session.sport} · ${session.teamName} vs ${session.opponentName}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              AppText('결과: ${session.resultLabel}'),
              AppText('장소: ${session.place}'),
              AppText(
                '일시: ${session.matchAt.year}.${session.matchAt.month}.${session.matchAt.day}',
              ),
              const SizedBox(height: 10),
              const AppText('참가 사실과 경기 결과가 맞는지 확인한 뒤 인증해주세요.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const AppText('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const AppText('참가 인증'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        final beforeProfile = context.read<AppState>().members.profile;
        final beforeXp = beforeProfile?.tierExperiencePoints ?? 0;
        final beforeTier = WorkoutTier.forXp(beforeXp);
        final success = await context
            .read<AppState>()
            .members
            .confirmWorkoutQrSession(session);
        if (!mounted) return;
        final afterProfile = context.read<AppState>().members.profile;
        final afterXp = afterProfile?.tierExperiencePoints ?? beforeXp;
        final afterTier = WorkoutTier.forXp(afterXp);
        final earnedXp = afterXp - beforeXp;
        final tierUp = beforeTier.displayName == afterTier.displayName
            ? ''
            : ' · ${afterTier.displayName} 티어 승급!';
        final message = success
            ? '운동 인증 완료 · +$earnedXp XP$tierUp'
            : context.read<AppState>().members.error ?? '인증하지 못했어요.';
        setState(() {
          _status = message;
          _lastHandledValue = raw;
        });
      } else if (mounted) {
        setState(() {
          _status = '운동 인증을 취소했어요.';
          _lastHandledValue = raw;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _status = error.message;
          _lastHandledValue = raw;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = 'QR을 처리하지 못했어요. 다시 스캔해주세요.';
          _lastHandledValue = raw;
        });
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppText(
                      '카메라를 사용할 수 없어요. 앱의 카메라 권한을 허용한 뒤 다시 시도해주세요.\n$error',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                onDetect: (capture) {
                  if (capture.barcodes.isEmpty) return;
                  final raw = capture.barcodes.first.rawValue;
                  if (raw != null && raw.isNotEmpty) {
                    unawaited(_handleRawValue(raw));
                  }
                },
              ),
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),
              if (_processing)
                const Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            children: [
              const AppText('운동 주최자가 발급한 QR 코드를 사각형 안에 맞춰주세요.'),
              if (_status != null) ...[
                const SizedBox(height: 8),
                AppText(
                  _status!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _status!.contains('인증 완료')
                        ? scheme.primary
                        : scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: _processing
                      ? null
                      : () => setState(() {
                          _status = null;
                          _lastHandledValue = null;
                        }),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const AppText('다시 스캔'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QrHistoryTab extends StatelessWidget {
  const _QrHistoryTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    if (profile == null) return const SizedBox.shrink();
    final sessions =
        app.members.operations.workoutSessions
            .where(
              (e) =>
                  e.hostId == profile.id || e.attendeeIds.contains(profile.id),
            )
            .toList()
          ..sort((a, b) => b.matchAt.compareTo(a.matchAt));
    if (sessions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: AppText('아직 QR로 인증한 운동이 없어요.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final session = sessions[index];
        final host = session.hostId == profile.id;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              child: Icon(
                session.sport == '런닝'
                    ? Icons.directions_run_rounded
                    : Icons.sports_basketball_rounded,
              ),
            ),
            title: AppText(
              '${session.sport} · ${session.teamName}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: AppText(
              '${session.place}\n${session.resultLabel} · ${session.attendeeIds.length}명 출석 확인 · ${host && !session.attendeeIds.contains(session.hostId) ? '참가자 인증 대기' : 'XP 지급 조건 확인됨'}',
            ),
            isThreeLine: true,
            trailing: Chip(label: AppText(host ? '주최' : '참가')),
          ),
        );
      },
    );
  }
}

class _PrototypeNotice extends StatelessWidget {
  const _PrototypeNotice();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const AppText(
        'QR 발급만으로 출석이나 XP가 지급되지 않아요. 다른 회원이 QR을 스캔하고 참가 인증을 완료하면 참가자와 주최자의 개인 티어 경험치가 각각 1회 지급돼요. DEMO는 기기에만 저장되며 실제 경기 결과를 증명하거나 공개 랭킹을 변경하지 않아요.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }
}
