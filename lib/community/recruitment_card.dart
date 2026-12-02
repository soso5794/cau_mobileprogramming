import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../group_merge/merge_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../models/sport_icons.dart';
import '../members/member_widgets.dart';
import '../routing/app_routes.dart';
import 'community_data.dart';

class RecruitmentCard extends StatelessWidget {
  const RecruitmentCard({super.key, required this.post});
  final RecruitmentPreview post;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('recruitment-${post.id}'),
        onTap: () => context.push('/community/posts/${post.id}'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(sportIcon(post.sport), color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      post.sport,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(post.sourceLabel, style: const TextStyle(fontSize: 12)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                post.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${post.time} · ${post.place}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    label: Text(post.condition),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(post.peopleLabel),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RecruitmentDetailScreen extends StatelessWidget {
  const RecruitmentDetailScreen({super.key, required this.post});
  final RecruitmentPreview post;

  Future<void> _delete(BuildContext context, RecruitmentPreview target) async {
    final vm = context.read<AppState>().members;
    final owner = vm.profile?.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('모집글을 삭제하시겠어요?'),
        content: const Text(
          '삭제한 글은 복구할 수 없으며 진행 중인 병합 요청은 종료됩니다.'
          '\n참가한 회원이 있다면 참가도 취소됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true || owner != vm.profile?.id) {
      return;
    }
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final path = router.routeInformationProvider.value.uri.path;
    final ok = await vm.deleteOwnRecruitment(target.id);
    if (owner != vm.profile?.id ||
        !messenger.mounted ||
        router.routeInformationProvider.value.uri.path != path) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? '모집글을 삭제했어요.' : vm.error ?? '삭제하지 못했어요. 다시 시도해주세요.'),
      ),
    );
    if (ok) router.go('/community/${AppRoutes.sportId(target.sport)}');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final post = vm.operations.posts
        .where((p) => p.id == this.post.id)
        .firstOrNull;
    if (post == null) {
      return const MemberPage(
        title: '모집글 상세',
        child: Text('종료되거나 삭제된 모집글입니다. 커뮤니티에서 최신 모집글을 확인해주세요.'),
      );
    }
    final shared = vm.sharedMode;
    return MemberPage(
      title: '모집글 상세',
      actions: [
        if (!vm.isOperator &&
            vm.profile != null &&
            post.authorId == vm.profile?.id &&
            !post.isDemo &&
            !post.merged &&
            post.recruitmentInput != null)
          IconButton(
            key: const Key('delete-own-recruitment'),
            tooltip: '모집글 삭제',
            onPressed: vm.busy ? null : () => _delete(context, post),
            icon: const Icon(Icons.delete_outline),
          ),
      ],
      onBack: () =>
          context.canPop() ? context.pop() : context.go(AppRoutes.community),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Chip(
            label: Text(
              post.isDemo
                  ? '예시 모집 · 실제 신청 불가'
                  : post.merged
                  ? '병합 확정 · 모집 종료'
                  : post.isMemberPost && post.recruitmentInput != null
                  ? (shared ? '회원 등록 · 공용 참가' : '회원 등록 · 기기 내 참가')
                  : '${post.sourceLabel} · 참가 신청 준비 중',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            post.title,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Text('${post.sport} · ${post.peopleLabel}'),
          const SizedBox(height: 12),
          Text(
            '일시  ${post.time}\n장소  ${post.place}\n모집 조건  ${post.condition}',
            style: const TextStyle(height: 1.8),
          ),
          if (post.attendees.contains(vm.profile?.id) &&
              !post.isDemo &&
              post.recruitmentInput != null) ...[
            const SizedBox(height: 12),
            const Text('내 운동 캘린더에 자동으로 등록됩니다. 참가 취소·모집 삭제 시 연결된 일정도 제거됩니다.'),
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.me),
              icon: const Icon(Icons.calendar_month),
              label: const Text('내 캘린더 보기'),
            ),
          ],
          const Divider(height: 32),
          Text(post.description, style: const TextStyle(height: 1.7)),
          const SizedBox(height: 24),
          Text('준비물', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(post.equipment),
          if (post.recruitmentInput != null) ...[
            const SizedBox(height: 12),
            if (post.recruitmentInput!.location != null) ...[
              if (post.recruitmentInput!.location!.address.isNotEmpty)
                Text('주소: ${post.recruitmentInput!.location!.address}'),
              Text(
                '지도 위치 지정됨 (${post.recruitmentInput!.location!.latitude.toStringAsFixed(5)}, ${post.recruitmentInput!.location!.longitude.toStringAsFixed(5)})',
              ),
            ],
            Text('병합 허용: ${post.recruitmentInput!.allowMerge ? '예' : '아니오'}'),
            if (post.extraConditions.isNotEmpty)
              Text('추가 조건: ${post.extraConditions.join(' · ')}'),
          ],
          const SizedBox(height: 24),
          Text(
            post.isDemo
                ? '화면 확인용 모집글입니다. 일정·장소는 실제 모임이나 예약을 의미하지 않으며, 참가 신청은 아직 지원하지 않아요.'
                : post.isMemberPost
                ? (shared
                      ? (vm.profile?.isDemo == true
                            ? 'DEMO 개인 작업 공간의 서버에 참가 및 병합 요청이 저장됩니다.'
                            : '참가 및 병합 요청은 공용 서버에 저장됩니다. 시설 예약을 의미하지는 않아요.')
                      : '이 기기에 저장된 회원 모집글입니다. 참가 및 병합 요청은 다른 기기와 공유되지 않아요.')
                : '운영자가 등록한 모집글입니다. 앱 내 참가 신청·시설 예약은 아직 지원하지 않아요.',
          ),
          const SizedBox(height: 20),
          const MergeRefreshButton(),
          RecruitmentMergeActions(post: post),
          TextButton(
            onPressed: () =>
                context.go('/community/${AppRoutes.sportId(post.sport)}'),
            child: Text('${post.sport} 커뮤니티 보기'),
          ),
        ],
      ),
    );
  }
}
