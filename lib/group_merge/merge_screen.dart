import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../community/community_data.dart';
import '../models/app_state.dart';
import 'merge_model.dart';
import 'merge_ai.dart';

void openMergeRecommendations(BuildContext context, String postId) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MergeRecommendations(postId: postId),
      ),
    );
void openMergeInbox(BuildContext context, {String? postId}) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => MergeInbox(postId: postId)));

class MergeRecommendations extends StatelessWidget {
  const MergeRecommendations({super.key, required this.postId});
  final String postId;
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final source = vm.operations.posts.where((p) => p.id == postId).firstOrNull;
    final candidates = source == null || source.authorId != vm.profile?.id
        ? <MergeCandidate>[]
        : recommendGroups(source, vm.operations.posts);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 모임 병합 추천'),
        actions: const [MergeRefreshButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (source != null) ...[
            Text(source.title, style: Theme.of(context).textTheme.titleLarge),
            Text(
              '현재 ${source.peopleLabel} · 최소 ${source.recruitmentInput?.minPeople ?? 0}명',
            ),
          ],
          const Text('동일 종목 · 3km 이내 · 공통 시간 30분 이상 · 전체 최소/최대 인원 충족'),
          const Text(
            '티어 및 실제 포지션 충족 여부는 아직 확인할 수 없어요. 모든 참가자가 최종 조건을 확인해야 합니다.',
          ),
          const SizedBox(height: 12),
          Text(
            '병합 후보 ${candidates.length}개 (2~3개 모임 조합)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (candidates.isEmpty)
            const Text('현재 조건을 충족하는 모임이 없어요. 병합 허용, 지도 좌표, 참가 인원과 일정을 확인해주세요.'),
          for (final c in candidates)
            Card(
              child: ListTile(
                title: Text(c.posts.skip(1).map((p) => p.title).join(' + ')),
                subtitle: Text(
                  '${c.posts.length}개 모임 · 병합 후 ${c.members.length}/${c.input.maxPeople}명\n최대 거리 ${c.distanceKm.toStringAsFixed(2)}km · 공통 ${c.overlapMinutes}분\n${c.extras.where((e) => e.isNotEmpty).length <= 1 ? '추가 조건 수용 확인' : '추가 조건 AI 분석 가능'}',
                ),
                trailing: Text('${c.score}점'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MergeProposalScreen(candidate: c),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MergeFacts extends StatelessWidget {
  const MergeFacts({super.key, required this.candidate});
  final MergeCandidate candidate;
  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < c.posts.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '모임 ${i + 1}: ${c.posts[i].title}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${c.posts[i].peopleLabel} · ${c.posts[i].time} · ${c.posts[i].place}',
                  ),
                  Text('추가 사항 원문: ${c.extras[i].isEmpty ? '없음' : c.extras[i]}'),
                ],
              ),
            ),
          ),
        const Divider(),
        Text('병합 시 제안하는 정형 조건', style: Theme.of(context).textTheme.titleMedium),
        Text(
          '${c.input.sport} · ${c.members.length}/${c.input.maxPeople}명 (최소 ${c.input.minPeople}명)\n${c.input.schedule}\n${c.input.place}\n강도: ${c.input.intensity}\n${c.input.fields.entries.map((e) => '${e.key}: ${e.value}').join(' · ')}',
        ),
        const Text(
          '공통 시간과 요청자 모임 장소·강도를 기준으로 제안합니다. 이동 및 경기 방식, 실제 역할은 참가자들이 확인해주세요.',
        ),
      ],
    );
  }
}

class MergeProposalScreen extends StatefulWidget {
  const MergeProposalScreen({super.key, required this.candidate});
  final MergeCandidate candidate;
  @override
  State<MergeProposalScreen> createState() => _MergeProposalScreenState();
}

class _MergeProposalScreenState extends State<MergeProposalScreen> {
  late final TextEditingController _terms = TextEditingController(
    text: widget.candidate.originalTerms,
  );
  MergeReview? _review;
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _terms.dispose();
    super.dispose();
  }

  Future<void> _analyse() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await MergeAi.review(
        widget.candidate.extras,
        proposal: _terms.text == widget.candidate.originalTerms
            ? ''
            : _terms.text,
      );
      if (mounted) setState(() => _review = result);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'AI 서버 연결 또는 응답에 실패했어요. 직접 조건을 협의할 수 있어요.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final vm = context.read<AppState>().members;
    if (_terms.text.length > 1000 ||
        (widget.candidate.originalTerms.isNotEmpty &&
            _terms.text.trim().isEmpty)) {
      setState(() => _error = '추가 사항을 모두 확인하고 1~1000자로 제안해주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await vm.requestMerge(widget.candidate, _terms.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = vm.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('병합 조건 제안')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        MergeFacts(candidate: widget.candidate),
        const SizedBox(height: 12),
        Text(
          widget.candidate.extras.where((e) => e.isNotEmpty).length <= 1
              ? '추가 사항이 없는 쪽에도 조건 수용 여부를 요청합니다.'
              : '원문 조건을 비교하여 통합 조건과 충돌 시 협상안을 제안합니다.',
        ),
        if (widget.candidate.extras.where((e) => e.isNotEmpty).length > 1)
          OutlinedButton.icon(
            onPressed: _busy ? null : _analyse,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('AI 추가 사항 분석'),
          ),
        if (_review != null) ...[
          Text(_review!.summary),
          for (final s in _review!.conflicts) Text('충돌: $s'),
          for (final p in _review!.proposals)
            Card(
              child: ListTile(
                title: Text(p),
                trailing: const Icon(Icons.check),
                onTap: _busy ? null : () => setState(() => _terms.text = p),
              ),
            ),
        ],
        TextField(
          controller: _terms,
          enabled: !_busy,
          maxLength: 1000,
          minLines: 3,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: '최종 제안할 추가 조건 (직접 수정 가능)',
          ),
        ),
        const Text('제안은 자동 확정이 아닙니다. 기존 원문과 변경된 조건을 모든 참가자가 확인한 후 동의해야 합니다.'),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (_busy) const LinearProgressIndicator(),
        FilledButton(
          onPressed: _busy ? null : _send,
          child: const Text('조건 확인 및 병합 요청 보내기'),
        ),
      ],
    ),
  );
}

class MergeInbox extends StatelessWidget {
  const MergeInbox({super.key, this.postId});
  final String? postId;
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final id = vm.profile?.id;
    final requests = vm.operations.mergeRequests
        .where((r) => r.requiredIds.contains(id) &&
            (postId == null || r.postIds.contains(postId) || postId == 'merged-${r.id}'))
        .toList();
    String label(MergeRequest r) => switch (r.state) {
      'completed' => '병합 완료',
      'rejected' => '거절됨',
      'expired' => '조건 변경으로 종료',
      _ =>
        r.currentCandidate(vm.operations.posts) == null
            ? '조건 변경 / 만료'
            : '동의 대기',
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('모임 병합 관리'),
        actions: const [MergeRefreshButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            vm.sharedMode
                ? (vm.profile?.isDemo == true
                      ? 'DEMO 전용 서버 공간에 저장된 병합 요청입니다. 예시 회원의 수락은 시연용으로 자동 처리됩니다.'
                      : '공용 서버에 저장된 병합 요청입니다. 새로고침으로 다른 참가자의 응답을 확인해주세요.')
                : '로컬 DEMO 계정의 요청은 이 기기에만 저장됩니다.',
          ),
          for (final sent in [false, true]) ...[
            const SizedBox(height: 16),
            Text(
              sent ? '보낸 요청' : '받은 요청',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (!requests.any((r) => (r.initiator == id) == sent))
              const Text('요청 없음'),
            for (final r in requests.where((r) => (r.initiator == id) == sent))
              Card(
                child: ListTile(
                  title: Text('${r.postIds.length}개 모임 병합 · ${label(r)}'),
                  subtitle: Text(
                    '제안 ${r.revision}차 · 동의 ${r.approvedIds.length}/${r.requiredIds.length}명\n${r.terms.isEmpty ? '추가 사항 없음' : r.terms}',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MergeRequestScreen(requestId: r.id),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class MergeRequestScreen extends StatefulWidget {
  const MergeRequestScreen({super.key, required this.requestId});
  final String requestId;
  @override
  State<MergeRequestScreen> createState() => _MergeRequestScreenState();
}

class _MergeRequestScreenState extends State<MergeRequestScreen> {
  final _counter = TextEditingController();
  String? _error;
  MergeReview? _review;
  bool _busy = false;
  @override
  void dispose() {
    _counter.dispose();
    super.dispose();
  }

  Future<void> _respond(MergeRequest r, String action) async {
    final vm = context.read<AppState>().members;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await vm.respondMerge(
      r.id,
      r.revision,
      action,
      terms: _counter.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = ok ? null : vm.error;
      _review = null;
    });
    if (ok) _counter.clear();
  }

  Future<void> _analyse(MergeCandidate c) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final review = await MergeAi.review(c.extras, proposal: _counter.text);
      if (mounted) setState(() => _review = review);
    } catch (_) {
      if (mounted) setState(() => _error = 'AI 분석을 사용할 수 없어요. 직접 협의해주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final id = vm.profile?.id;
    final r = vm.operations.mergeRequests
        .where((r) => r.id == widget.requestId && r.requiredIds.contains(id))
        .firstOrNull;
    final c = r?.currentCandidate(vm.operations.posts);
    if (r == null) {
      return const Scaffold(body: Center(child: Text('요청을 찾을 수 없어요.')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('병합 요청 및 협의'),
        actions: const [MergeRefreshButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '제안 ${r.revision}차 · 동의 ${r.approvedIds.length}/${r.requiredIds.length}명',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (c != null) MergeFacts(candidate: c),
          const Divider(),
          Text('현재 합의 제안: ${r.terms.isEmpty ? '추가 사항 없음' : r.terms}'),
          if (r.state == 'completed')
            const Text('모든 참가자 동의 완료. 커뮤니티에 병합 확정 모임이 등록되었습니다.')
          else if (r.state != 'pending' || c == null)
            const Text('거절되었거나 인원·일정 변경으로 만료된 요청입니다.')
          else ...[
            if (r.approvedIds.contains(id))
              const Text('현재 제안에 동의했습니다. 다른 참가자 동의를 기다리고 있어요.'),
            FilledButton(
              onPressed: _busy || r.approvedIds.contains(id)
                  ? null
                  : () => _respond(r, 'accept'),
              child: const Text('이 조건에 동의'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _respond(r, 'reject'),
              child: const Text('병합 거절 / 동의 철회'),
            ),
            if (c.posts.any((p) => p.authorId == id)) ...[
              const Divider(),
              const Text('모집자 수정 제안 · 새 제안 시 기존 동의는 초기화됩니다.'),
              TextField(
                controller: _counter,
                enabled: !_busy,
                maxLength: 1000,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: '전체 추가 조건 수정 제안'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _analyse(c),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('AI 재분석'),
              ),
              if (_review != null) ...[
                Text(_review!.summary),
                for (final s in _review!.conflicts) Text('충돌: $s'),
                for (final p in _review!.proposals)
                  ListTile(
                    title: Text(p),
                    onTap: _busy
                        ? null
                        : () => setState(() => _counter.text = p),
                  ),
              ],
              FilledButton(
                onPressed: _busy ? null : () => _respond(r, 'counter'),
                child: const Text('수정 조건 제안하기'),
              ),
            ],
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}

class RecruitmentMergeActions extends StatelessWidget {
  const RecruitmentMergeActions({super.key, required this.post});
  final RecruitmentPreview post;
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final id = vm.profile?.id;
    final input = post.recruitmentInput;
    if (input == null ||
        post.authorId == null ||
        id == null ||
        vm.isOperator ||
        post.isDemo) {
      return const FilledButton(onPressed: null, child: Text('참가 신청 준비 중'));
    }
    final owner = post.authorId == id,
        joined = post.attendees.contains(id),
        future = input.start.isAfter(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('현재 ${post.peopleLabel} · 최소 ${input.minPeople}명'),
        if (post.merged)
          const Text('병합 확정 · 모집 종료')
        else if (!future)
          const Text('운동 시간이 지났어요.')
        else if (owner) ...[
          const Text('내 모집글 · 모집자는 기본 참가자입니다.'),
          if (isShortGroup(post, DateTime.now()))
            FilledButton.icon(
              onPressed: () => openMergeRecommendations(context, post.id),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('AI 모임 병합 추천'),
            ),
          if (input.allowMerge && input.location == null)
            const Text('병합 추천에는 지도 좌표가 필요합니다.'),
        ] else
          FilledButton(
            onPressed:
                vm.busy || (!joined && post.attendees.length >= input.maxPeople)
                ? null
                : () async {
                    final ok = await vm.changeParticipation(post.id, !joined);
                    if (context.mounted && !ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(vm.error ?? '처리할 수 없어요.')),
                      );
                    }
                  },
            child: Text(
              joined
                  ? '참가 취소'
                  : post.attendees.length >= input.maxPeople
                  ? '모집 마감'
                  : (vm.sharedMode
                        ? (vm.profile?.isDemo == true ? '참가하기 (DEMO 서버)' : '참가하기')
                        : '참가하기 (내 기기)'),
            ),
          ),
        OutlinedButton(
          onPressed: () => openMergeInbox(context, postId: post.id),
          child: const Text('모임 병합 관리'),
        ),
      ],
    );
  }
}

/// Explicit refresh also works on desktop, where pull-to-refresh is not obvious.
class MergeRefreshButton extends StatelessWidget {
  const MergeRefreshButton({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    if (!vm.sharedMode) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: '공용 데이터 새로고침',
      icon: const Icon(Icons.refresh),
      onPressed: vm.busy
          ? null
          : () async {
              final ok = await vm.refresh();
              if (context.mounted && !ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(vm.error ?? '새로고침에 실패했어요.')),
                );
              }
            },
    );
  }
}
