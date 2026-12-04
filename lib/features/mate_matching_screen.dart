import 'dart:convert';

import 'package:flutter/material.dart';

import '../ai/ai_gateway.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../members/member_models.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import 'mate_matcher.dart';
import 'mate_request.dart';
import 'workout_tier.dart';
import '../routing/app_routes.dart';

class MateMatchingScreen extends StatefulWidget {
  const MateMatchingScreen({super.key});

  @override
  State<MateMatchingScreen> createState() => _MateMatchingScreenState();
}

class _MateMatchingScreenState extends State<MateMatchingScreen> {
  String? _sport;
  bool _aiAnalyzing = false;
  String? _aiSummary;
  String? _aiError;
  String? _expandedMemberId;
  String? _actionMessage;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    if (profile == null) return const SizedBox.shrink();
    final sports = profile.sports;
    final selected = sports.contains(_sport)
        ? _sport!
        : (sports.isEmpty ? '' : sports.first);
    final suggestions = selected.isEmpty
        ? const <_MateSuggestion>[]
        : _buildSuggestions(
            profile,
            app.members.matchingProfiles,
            selected,
          );
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 운동 메이트 매칭'),
        actions: [
          if (app.members.sharedMode && !profile.isDemo)
            IconButton(
              tooltip: '요청 새로고침',
              onPressed: app.members.busy ? null : () => app.members.refresh(),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            '나와 잘 맞는 운동 메이트',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            profile.isDemo
                ? '시연용 회원 프로필을 비교하고 초대부터 일정 확정까지 체험할 수 있어요.'
                : '모집글이 아닌 실제 회원 프로필을 비교해 나와 잘 맞는 운동 상대를 추천해요.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if (profile.isDemo) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer.withAlpha(110),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'DEMO 체험 모드입니다. 시연용 프로필에만 초대가 저장되며 실제 회원에게 알림이 전송되지 않습니다. 초대 수락·거절과 일정 확정은 아래 시뮬레이션 버튼을 눌러 직접 체험할 수 있어요.',
                style: TextStyle(fontSize: 12, height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (sports.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.sports_outlined, size: 40),
                    const SizedBox(height: 8),
                    const Text('먼저 관심 운동을 등록해주세요.'),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => context.push(AppRoutes.editProfile),
                      child: const Text('운동 프로필 설정'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final sport in sports)
                  ChoiceChip(
                    label: Text(sport),
                    selected: sport == selected,
                    onSelected: (_) => setState(() { _sport = sport; _aiSummary = null; _aiError = null; }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _MyMatchCriteria(profile: profile, sport: selected),
            if (app.usesLocalAi) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer.withAlpha(90),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '현재 로컬 모드에서는 기본 매칭 점수만 계산해요. 실제 AI 후보 분석은 공용 서버 모드에서 사용할 수 있어요.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('ai-mate-match-analyze'),
              onPressed: _aiAnalyzing || suggestions.isEmpty || app.usesLocalAi
                  ? null
                  : () => _analyzeMatches(app, profile, selected, suggestions),
              icon: _aiAnalyzing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: Text(_aiAnalyzing ? 'AI가 메이트를 분석하고 있어요...' : (app.usesLocalAi ? '실제 AI 분석은 서버 모드에서 사용' : 'AI로 메이트 추천 분석')),
            ),
            if (_aiError != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(_aiError!, style: TextStyle(color: scheme.error, fontSize: 12))),
            if (_aiSummary != null)
              Card(
                color: scheme.primaryContainer.withAlpha(100),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('AI 매칭 분석', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(_aiSummary!, style: const TextStyle(height: 1.4)),
                  ]),
                ),
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '추천 결과',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${suggestions.length}명',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (suggestions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    '조건에 맞는 다른 회원이 아직 없어요. 관심 종목이나 운동 프로필을 확인해 주세요.',
                  ),
                ),
              ),
            for (final suggestion in suggestions) ...[
              _SuggestionCard(
                key: ValueKey('mate-suggestion-${suggestion.member.id}'),
                suggestion: suggestion,
                onOpenMember: () => setState(() {
                  _expandedMemberId = _expandedMemberId == suggestion.member.id
                      ? null
                      : suggestion.member.id;
                }),
              ),
              if (_expandedMemberId == suggestion.member.id)
                _MateInvitePanel(
                  key: ValueKey('mate-invite-${suggestion.member.id}'),
                  member: suggestion.member,
                  sport: selected,
                  busy: app.members.busy,
                  onCancel: () => setState(() => _expandedMemberId = null),
                  onSend: (message) => _sendMateRequest(
                    suggestion.member,
                    selected,
                    message,
                  ),
                ),
            ],
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  '상호 매칭 요청',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${app.members.operations.mateRequests.where((r) => r.involves(profile.id)).length}건',
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_actionMessage != null)
            Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_actionMessage!),
              ),
            ),
          if (app.members.operations.mateRequests.where((r) => r.involves(profile.id)).isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('아직 주고받은 초대가 없어요. 추천 회원에게 함께 운동을 제안해보세요.'),
              ),
            ),
          for (final request in app.members.operations.mateRequests
              .where((r) => r.involves(profile.id)))
            _MateRequestCard(
              key: ValueKey('mate-request-${request.id}'),
              request: request,
              currentMemberId: profile.id,
              busy: app.members.busy,
              isDemo: profile.isDemo,
              onAccept: () => _respondMate(request.id, 'accept'),
              onReject: () => _respondMate(request.id, 'reject'),
              onPropose: (proposal) =>
                  _proposeMateSchedule(request, profile, proposal),
              onConfirm: () => _respondMate(request.id, 'confirm'),
              onDemoAccept: () => _respondMate(request.id, 'demo-accept'),
              onDemoReject: () => _respondMate(request.id, 'demo-reject'),
              onDemoConfirm: () => _respondMate(request.id, 'demo-confirm'),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withAlpha(100),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              profile.isDemo
                  ? '추천 대상은 앱에 포함된 시연용 공개 운동 프로필입니다. 요청과 확정 일정은 현재 DEMO 작업 공간에만 저장되며 실제 회원 계정과 공유되지 않습니다.'
                  : '추천 대상은 모집글이 아닌 다른 회원의 공개 운동 프로필입니다. 기본 적합도 점수는 앱이 계산하고, AI 분석은 상위 회원의 특징과 공통점, 함께할 운동을 설명합니다. 이메일·계정 ID는 AI에 전송하지 않아요.',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _analyzeMatches(
    AppState app,
    MemberProfile profile,
    String sport,
    List<_MateSuggestion> suggestions,
  ) async {
    if (_aiAnalyzing) return;
    setState(() {
      _aiAnalyzing = true;
      _aiSummary = null;
      _aiError = null;
    });

    String compact(String? value, {int max = 48}) {
      final text = (value ?? '').trim();
      if (text.isEmpty) return '미설정';
      return text.length <= max ? text : '${text.substring(0, max)}…';
    }

    final myAnswers = profile.answers[sport] ?? const <String, String>{};
    final isRunning = sport == '런닝';
    final myProfile = <String, String>{
      '지역': compact(profile.common['region'], max: 24),
      '가능 시간': compact(profile.common['times'], max: 24),
      '운동 목적': compact(
        profile.common['purposes'] ?? profile.common['purpose'],
        max: 32,
      ),
      '실력/페이스': compact(
        isRunning ? myAnswers['pace'] : myAnswers['skill'],
        max: 20,
      ),
      '포지션/목표 거리': compact(
        isRunning ? myAnswers['distance'] : myAnswers['positions'],
        max: 20,
      ),
      '주간 빈도': compact(myAnswers['frequency'], max: 16),
    };

    // Only the two highest-ranked results are sent. Public profile fields only;
    // account IDs, email addresses, XP totals and other private fields are excluded.
    // AI 분석에는 상위 회원 프로필만 전달한다. 모집글은 후보에 포함하지 않는다.
    final candidates = suggestions.take(2).map((item) {
      final member = item.member;
      final answers = member.answers[sport] ?? const <String, String>{};
      return <String, String>{
        '구분': '회원',
        '닉네임': compact(member.nickname, max: 16),
        '지역': compact(member.common['region'], max: 24),
        '가능 시간': compact(member.common['times'], max: 24),
        '운동 목적': compact(
          member.common['purposes'] ?? member.common['purpose'],
          max: 32,
        ),
        '실력/페이스': compact(
          isRunning ? answers['pace'] : answers['skill'],
          max: 20,
        ),
        '포지션/목표 거리': compact(
          isRunning ? answers['distance'] : answers['positions'],
          max: 20,
        ),
        '주간 빈도': compact(answers['frequency'], max: 16),
        '자기소개': compact(member.common['bio'], max: 64),
      };
    }).toList();

    final payload = jsonEncode({
      '종목': sport,
      '내 프로필': myProfile,
      '추천 후보': candidates,
    });
    final prompt = '''너는 운동 메이트 추천 코치다. 아래 공개 프로필 정보만 근거로 짧고 구체적으로 분석해줘.
아래 회원 후보만 분석하고 모집글이나 팀 모집 정보는 분석하지 마. 후보마다 다음 3가지를 작성해:
1. 상대 소개: 어떤 운동 스타일의 사람인지 핵심 특징을 요약.
2. 나와 비슷한 점: 두 프로필에 실제로 공통으로 적힌 항목을 1~2개 비교.
3. 함께할 운동 제안: 두 사람의 실력·포지션·목표에 맞는 구체적인 연습이나 경기 방식 제안.
일반적인 칭찬이나 '잘 맞을 것 같아요' 같은 뻔한 문장은 쓰지 마. 정보가 없으면 미설정이라고 하고 추측하지 마. 후보 닉네임을 사용하고, 최대 2명만 분석해. 점수나 추천 순위는 평가하거나 변경하지 마. 한국어로 후보당 3문장 이내로 답해.

프로필 데이터:
$payload''';

    try {
      final answer = await app.aiGateway.answer([
        AiTurn(prompt, fromUser: true),
      ]);
      if (!mounted) return;
      setState(() {
        _aiSummary = answer;
        _aiAnalyzing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _aiError = error is AiFailure
            ? error.message
            : 'AI 분석을 완료하지 못했어요. 기본 점수 추천은 계속 사용할 수 있어요.';
        _aiAnalyzing = false;
      });
    }
  }

  Future<void> _respondMate(String requestId, String action) async {
    final app = context.read<AppState>();
    final ok = await app.members.respondMate(requestId, action);
    if (!mounted) return;
    final message = ok
        ? switch (action) {
            'accept' => '초대를 수락했어요. 이제 운동 일정을 협의할 수 있어요.',
            'reject' => '초대를 거절했어요.',
            'confirm' => '운동 일정이 확정되어 양쪽 캘린더에 저장됐어요.',
            'demo-accept' => '시연 상대가 초대를 수락한 것으로 처리했어요.',
            'demo-reject' => '시연 상대가 초대를 거절한 것으로 처리했어요.',
            'demo-confirm' => '시연 상대가 일정을 확정했어요. 내 DEMO 캘린더에 저장됐어요.',
            _ => '요청 상태를 변경했어요.',
          }
        : app.members.error ?? '요청을 처리하지 못했어요.';
    setState(() => _actionMessage = message);
  }

  Future<void> _proposeMateSchedule(
    MateRequest request,
    MemberProfile profile,
    _MateScheduleProposal proposal,
  ) async {
    if (!proposal.scheduledAt.isAfter(
      DateTime.now().add(const Duration(minutes: 5)),
    )) {
      setState(() => _actionMessage = '현재 시각보다 5분 이후의 시간을 선택해주세요.');
      return;
    }

    final app = context.read<AppState>();
    final ok = await app.members.respondMate(
      request.id,
      'propose',
      scheduledAt: proposal.scheduledAt,
      place: proposal.place,
      minutes: proposal.minutes,
    );
    if (!mounted) return;
    setState(() => _actionMessage = ok
        ? (profile.isDemo
            ? '일정을 제안했어요. 시연 상대가 확정하면 내 DEMO 캘린더에 저장돼요.'
            : '일정을 제안했어요. 상대가 확인하면 양쪽 캘린더에 확정돼요.')
        : app.members.error ?? '일정 제안에 실패했어요.');
  }

  Future<void> _sendMateRequest(
    MemberProfile member,
    String sport,
    String message,
  ) async {
    if (message.trim().isEmpty || !mounted) return;
    final app = context.read<AppState>();
    final ok = await app.members.requestMate(member.id, sport, message);
    if (!mounted) return;
    setState(() {
      _expandedMemberId = null;
      _actionMessage = ok
          ? (app.members.profile?.isDemo == true
              ? '${member.nickname}님에게 시연용 운동 초대를 만들었어요.'
              : '${member.nickname}님에게 운동 초대를 보냈어요.')
          : app.members.error ?? '초대 요청을 보내지 못했어요.';
    });
  }

}

class _MateRequestCard extends StatefulWidget {
  const _MateRequestCard({
    super.key,
    required this.request,
    required this.currentMemberId,
    required this.busy,
    required this.isDemo,
    required this.onAccept,
    required this.onReject,
    required this.onPropose,
    required this.onConfirm,
    required this.onDemoAccept,
    required this.onDemoReject,
    required this.onDemoConfirm,
  });

  final MateRequest request;
  final String currentMemberId;
  final bool busy;
  final bool isDemo;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final ValueChanged<_MateScheduleProposal> onPropose;
  final VoidCallback onConfirm;
  final VoidCallback onDemoAccept;
  final VoidCallback onDemoReject;
  final VoidCallback onDemoConfirm;

  @override
  State<_MateRequestCard> createState() => _MateRequestCardState();
}

class _MateRequestCardState extends State<_MateRequestCard> {
  bool _showScheduleForm = false;

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final currentMemberId = widget.currentMemberId;
    final busy = widget.busy;
    final isDemo = widget.isDemo;
    final incoming = request.isIncomingTo(currentMemberId);
    final other = request.otherNickname(currentMemberId);
    final statusText = switch (request.status) {
      'pending' => incoming ? '응답 필요' : isDemo ? '시연 상대 응답 대기' : '상대의 응답 대기 중',
      'accepted' => '초대 수락 · 일정 협의 가능',
      'rejected' => incoming ? '내가 거절한 요청' : '상대가 거절한 요청',
      'schedule_proposed' => request.proposedBy == currentMemberId
          ? isDemo ? '시연 일정 제안 완료' : '일정 제안 완료 · 상대 확인 대기'
          : '상대가 일정을 제안했어요',
      'confirmed' => '운동 일정 확정 · 캘린더 저장 완료',
      _ => '요청 상태 확인 필요',
    };
    final localDate = request.scheduledAt?.toLocal();
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.handshake_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$other · ${request.sport}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(label: Text(statusText), visualDensity: VisualDensity.compact),
              ],
            ),
            if (request.message.isNotEmpty) Text(request.message),
            if (request.hasSchedule && localDate != null) ...[
              const SizedBox(height: 8),
              Text(
                '${localDate.year}.${localDate.month.toString().padLeft(2, '0')}.${localDate.day.toString().padLeft(2, '0')} '
                '${localDate.hour.toString().padLeft(2, '0')}:${localDate.minute.toString().padLeft(2, '0')} · '
                '${request.place} · ${request.minutes}분',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            if (request.status == 'pending' && incoming) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: busy ? null : widget.onReject, child: const Text('거절'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: busy ? null : widget.onAccept, child: const Text('수락'))),
                ],
              ),
            ],
            if (isDemo && request.status == 'pending' && !incoming) ...[
              const SizedBox(height: 8),
              const Text(
                '시연 상대의 응답을 선택하세요. 실제 회원의 동의가 아니라 데모 동작 확인용입니다.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : widget.onDemoReject,
                      child: const Text('시연 상대 거절'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: busy ? null : widget.onDemoAccept,
                      child: const Text('시연 상대 수락'),
                    ),
                  ),
                ],
              ),
            ],
            if (request.status == 'accepted' || request.status == 'schedule_proposed') ...[
              const SizedBox(height: 8),
              if (request.status == 'schedule_proposed' && request.proposedBy != currentMemberId)
                FilledButton.icon(
                  onPressed: busy ? null : widget.onConfirm,
                  icon: const Icon(Icons.event_available),
                  label: const Text('제안된 일정으로 확정'),
                ),
              if (isDemo && request.status == 'schedule_proposed' && request.proposedBy == currentMemberId)
                FilledButton.icon(
                  onPressed: busy ? null : widget.onDemoConfirm,
                  icon: const Icon(Icons.event_available),
                  label: const Text('시연 상대 일정 확정'),
                ),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () => setState(() => _showScheduleForm = !_showScheduleForm),
                icon: const Icon(Icons.schedule),
                label: Text(_showScheduleForm
                    ? '일정 입력 닫기'
                    : request.status == 'accepted'
                        ? '시간·장소 제안하기'
                        : '다른 일정 제안하기'),
              ),
              if (_showScheduleForm)
                _MateScheduleForm(
                  request: request,
                  busy: busy,
                  onCancel: () => setState(() => _showScheduleForm = false),
                  onSubmit: (proposal) {
                    setState(() => _showScheduleForm = false);
                    widget.onPropose(proposal);
                  },
                ),
            ],
            if (request.status == 'confirmed')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(isDemo
                    ? '시연용 일정이 현재 DEMO 계정의 운동 캘린더에 저장되어 있어요. 실제 다른 회원의 캘린더에는 공유되지 않습니다.'
                    : '양쪽 회원의 운동 캘린더에 같은 일정이 등록되어 있어요.'),
              ),
          ],
        ),
      ),
    );
  }
}


class _MateInvitePanel extends StatefulWidget {
  const _MateInvitePanel({
    super.key,
    required this.member,
    required this.sport,
    required this.busy,
    required this.onCancel,
    required this.onSend,
  });

  final MemberProfile member;
  final String sport;
  final bool busy;
  final VoidCallback onCancel;
  final ValueChanged<String> onSend;

  @override
  State<_MateInvitePanel> createState() => _MateInvitePanelState();
}

class _MateInvitePanelState extends State<_MateInvitePanel> {
  late final TextEditingController _messageController;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(
      text: '${widget.member.nickname}님, 안녕하세요! ${widget.sport} 같이 운동해보고 싶어요. 편한 시간과 장소를 함께 정해볼까요?',
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    final answers = member.answers[widget.sport] ?? const <String, String>{};
    final isRunning = widget.sport == '런닝';
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(child: Icon(sportIcon(widget.sport))),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${member.nickname} 프로필',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (member.isDemo) const Chip(label: Text('시연용')),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${member.common['region'] ?? '지역 미설정'} · ${member.common['times'] ?? '시간 미설정'} · ${WorkoutTier.forXp(member.tierExperiencePoints).displayName}',
            ),
            const SizedBox(height: 4),
            Text(
              isRunning
                  ? '러닝 페이스 ${answers['pace'] ?? '미설정'} · 목표 거리 ${answers['distance'] ?? '미설정'}'
                  : '실력 ${answers['skill'] ?? '미설정'} · 포지션 ${answers['positions'] ?? '무관'}',
            ),
            const SizedBox(height: 4),
            Text(
              member.common['bio']?.trim().isNotEmpty == true
                  ? member.common['bio']!
                  : '등록된 자기소개가 없어요.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _messageController,
              minLines: 2,
              maxLines: 4,
              maxLength: 300,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: '초대 메시지',
                hintText: '함께 운동하고 싶은 이유나 희망 시간을 적어주세요.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.busy ? null : widget.onCancel,
                    child: const Text('닫기'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.busy || _messageController.text.trim().isEmpty
                        ? null
                        : () => widget.onSend(_messageController.text.trim()),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('초대 보내기'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MateScheduleProposal {
  const _MateScheduleProposal({
    required this.scheduledAt,
    required this.place,
    required this.minutes,
  });

  final DateTime scheduledAt;
  final String place;
  final int minutes;
}

class _MateScheduleForm extends StatefulWidget {
  const _MateScheduleForm({
    required this.request,
    required this.busy,
    required this.onCancel,
    required this.onSubmit,
  });

  final MateRequest request;
  final bool busy;
  final VoidCallback onCancel;
  final ValueChanged<_MateScheduleProposal> onSubmit;

  @override
  State<_MateScheduleForm> createState() => _MateScheduleFormState();
}

class _MateScheduleFormState extends State<_MateScheduleForm> {
  late final DateTime _firstDay;
  late DateTime _selectedDate;
  late int _selectedHour;
  late int _selectedMinute;
  late int _minutes;
  late final TextEditingController _placeController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _firstDay = DateTime(now.year, now.month, now.day);
    final existing = widget.request.scheduledAt?.toLocal();
    final existingDate = existing == null
        ? null
        : DateTime(existing.year, existing.month, existing.day);
    _selectedDate = existingDate != null && !existingDate.isBefore(_firstDay)
        ? existingDate
        : _firstDay.add(const Duration(days: 1));
    _selectedHour = existing?.hour ?? 18;
    _selectedMinute = [0, 15, 30, 45].contains(existing?.minute)
        ? existing!.minute
        : 0;
    _minutes = const [60, 90, 120, 150, 180].contains(widget.request.minutes)
        ? widget.request.minutes
        : 60;
    _placeController = TextEditingController(text: widget.request.place);
  }

  @override
  void dispose() {
    _placeController.dispose();
    super.dispose();
  }

  DateTime get _scheduledAt => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedHour,
        _selectedMinute,
      );

  bool get _canSubmit =>
      !widget.busy &&
      _placeController.text.trim().isNotEmpty &&
      _placeController.text.trim().length <= 120 &&
      _scheduledAt.isAfter(DateTime.now().add(const Duration(minutes: 5)));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withAlpha(90),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '운동 날짜',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          CalendarDatePicker(
            initialDate: _selectedDate,
            firstDate: _firstDay,
            lastDate: _firstDay.add(const Duration(days: 365)),
            onDateChanged: (value) => setState(() => _selectedDate = value),
          ),
          const SizedBox(height: 8),
          const Text('시작 시간', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (var hour = 0; hour < 24; hour++)
                ChoiceChip(
                  label: Text('${hour.toString().padLeft(2, '0')}시'),
                  selected: _selectedHour == hour,
                  onSelected: (_) => setState(() => _selectedHour = hour),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('분', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final minute in const [0, 15, 30, 45])
                ChoiceChip(
                  label: Text('${minute.toString().padLeft(2, '0')}분'),
                  selected: _selectedMinute == minute,
                  onSelected: (_) => setState(() => _selectedMinute = minute),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _placeController,
            maxLength: 120,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '운동 장소',
              hintText: '예: 중앙대학교 체육관',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 4),
          const Text('운동 시간', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final duration in const [60, 90, 120, 150, 180])
                ChoiceChip(
                  label: Text('$duration분'),
                  selected: _minutes == duration,
                  onSelected: (_) => setState(() => _minutes = duration),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (!_scheduledAt.isAfter(DateTime.now().add(const Duration(minutes: 5))))
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                '현재 시각보다 5분 이후의 시간을 선택해주세요.',
                style: TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.busy ? null : widget.onCancel,
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _canSubmit
                      ? () => widget.onSubmit(_MateScheduleProposal(
                            scheduledAt: _scheduledAt,
                            place: _placeController.text.trim(),
                            minutes: _minutes,
                          ))
                      : null,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('일정 제안 보내기'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MyMatchCriteria extends StatelessWidget {
  const _MyMatchCriteria({required this.profile, required this.sport});

  final MemberProfile profile;
  final String sport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final answers = profile.answers[sport] ?? const <String, String>{};
    final isRunning = sport == '런닝';

    String value(String? raw, String fallback) {
      final text = raw?.trim() ?? '';
      return text.isEmpty ? fallback : text;
    }

    final criteria = <String>[
      value(profile.common['region'], '지역 미설정'),
      value(profile.common['times'], '시간 미설정'),
      '활동 티어 ${WorkoutTier.forXp(profile.tierExperiencePoints).displayName}',
      if (isRunning) ...[
        '페이스 ${value(answers['pace'], '미설정')}',
        '목표 거리 ${value(answers['distance'], '미설정')}',
      ] else ...[
        value(answers['skill'], '실력 미설정'),
        value(answers['positions'], '포지션 미설정'),
      ],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withAlpha(150),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '내 매칭 기준',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final item in criteria)
                Chip(
                  label: Text(item),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: scheme.surface.withAlpha(220),
                  side: BorderSide(color: scheme.outlineVariant),
                  labelStyle: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MateSuggestion {
  const _MateSuggestion({
    required this.member,
    required this.score,
    required this.reasons,
  });

  final MemberProfile member;
  final int score;
  final List<String> reasons;
}

List<_MateSuggestion> _buildSuggestions(
  MemberProfile current,
  List<MemberProfile> profiles,
  String sport,
) {
  final suggestions = <_MateSuggestion>[];
  for (final candidate in profiles) {
    if (candidate.id == current.id || !candidate.sports.contains(sport)) {
      continue;
    }

    final result = MateMatcher.evaluate(
      me: current,
      candidate: candidate,
      sport: sport,
    );
    if (result.score <= 0) continue;

    suggestions.add(
      _MateSuggestion(
        member: candidate,
        score: result.score,
        reasons: result.reasons,
      ),
    );
  }

  suggestions.sort((a, b) => b.score.compareTo(a.score));
  return suggestions.take(12).toList();
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    super.key,
    required this.suggestion,
    required this.onOpenMember,
  });

  final _MateSuggestion suggestion;
  final VoidCallback onOpenMember;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final member = suggestion.member;
    final title = member.nickname;
    final subtitle =
        '${member.common['region'] ?? '지역 미설정'} · '
        '${member.common['times'] ?? '시간 미설정'} · '
        '${WorkoutTier.forXp(member.tierExperiencePoints).displayName}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.person_rounded,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${suggestion.score}점',
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final reason in suggestion.reasons.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(reason, style: const TextStyle(fontSize: 11)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onOpenMember,
              icon: const Icon(Icons.person_search_outlined),
              label: const Text('프로필 및 초대 문구 보기'),
            ),
            if (member.isDemo)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  '시연용 프로필',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
