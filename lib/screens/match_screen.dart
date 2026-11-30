import '../group_merge/merge_screen.dart';
import '../group_merge/merge_model.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../community/recruitment_card.dart';
import '../members/member_widgets.dart';
import '../routing/app_routes.dart';

class MatchScreen extends StatelessWidget {
  const MatchScreen({super.key, required this.sport});
  final String sport;
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final posts = context
        .watch<AppState>()
        .members
        .operations
        .posts
        .where((p) => p.sport == sport)
        .toList();
    return MemberPage(
      title: '$sport 커뮤니티',
      onBack: () =>
          context.canPop() ? context.pop() : context.go(AppRoutes.community),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '함께할 $sport 메이트',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('같은 종목을 즐기는 사람들의 모집글을 둘러보세요.'),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () =>
                context.push('/sports/${AppRoutes.sportId(sport)}/setup'),
            icon: const Icon(Icons.tune),
            label: const Text('내 종목 프로필 수정'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('recruitment-create'),
            onPressed: () => context.push(AppRoutes.recruitmentCreate(sport)),
            icon: const Icon(Icons.add),
            label: const Text('모집글 작성'),
          ),
          const SizedBox(height: 16),
          if (posts.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('아직 이 종목의 모집글이 없어요. 다른 관심 종목도 둘러보세요.'),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => openMergeInbox(context),
            icon: const Icon(Icons.inbox),
            label: const Text('모임 병합 관리'),
          ),
          for (final post in posts) ...[
            RecruitmentCard(post: post),
            if (post.authorId == vm.profile?.id &&
                isShortGroup(post, DateTime.now()))
              FilledButton.icon(
                onPressed: () => openMergeRecommendations(context, post.id),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('AI 모임 병합 추천'),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            vm.sharedMode && vm.profile?.isDemo != true
                ? '회원 모집글 및 참가·병합 요청은 공용 서버에 저장됩니다. 새로고침하면 최신 상태를 확인할 수 있어요.'
                : 'DEMO 모집글 및 참가·병합 요청은 이 기기에 저장됩니다.',
          ),
        ],
      ),
    );
  }
}
