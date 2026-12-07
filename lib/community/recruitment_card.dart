import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../group_merge/merge_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../models/sport_icons.dart';
import '../members/member_widgets.dart';
import '../routing/app_routes.dart';
import 'community_data.dart';
import '../design/photo_cards.dart';
import '../map/recruitment_pins.dart' show isRecruitmentOpen;

/// 커뮤니티 모집글 카드: 위쪽 종목 사진(제목·장소를 사진 위에) + 아래 정보 줄.
/// 참고 시안의 "Featured" 카드처럼 사진이 먼저 보이고, 글은 큰 대비로 읽히게 했다.
class RecruitmentCard extends StatelessWidget {
  const RecruitmentCard({super.key, required this.post});
  final RecruitmentPreview post;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final open = isRecruitmentOpen(post, DateTime.now());
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('recruitment-${post.id}'),
        onTap: () => context.push('/community/posts/${post.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 사진 + 사진 위 글씨 ──
            Stack(
              children: [
                Positioned.fill(
                  child: SportPhoto(
                    sport: post.sport,
                    variant: SportPhotoVariant.recruitment,
                  ),
                ),
                const Positioned.fill(child: PhotoShade(strength: 0.78)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 128),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _GlassTag(
                              icon: sportIcon(post.sport),
                              text: sportDisplayName(post.sport),
                            ),
                            _GlassTag(text: post.sourceLabel),
                            _GlassTag(
                              text: open ? '모집중' : '마감',
                              color: open ? scheme.primary : Colors.black54,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          post.isDemo || post.id.startsWith('sample-member-')
                              ? context.tr(post.title)
                              : post.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: AppText(
                                post.place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // ── 아래 정보 줄: 시간 · 조건 / 인원 · 참가하기 ──
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppText(
                          post.time,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _PlainTag(text: post.condition),
                            _PlainTag(
                              icon: Icons.group_outlined,
                              text: post.peopleLabel,
                              strong: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppText(
                        open ? '참가하기' : '자세히',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 사진 위 반투명 태그 (종목 · 출처 · 모집 상태)
class _GlassTag extends StatelessWidget {
  const _GlassTag({required this.text, this.icon, this.color});
  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color ?? Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: Colors.white24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
          ],
          // 좁은 화면·큰 글씨에서는 태그 안에서 줄바꿈 (옆으로 넘치지 않게)
          Flexible(
            child: AppText(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 카드 아래쪽 정보 태그
class _PlainTag extends StatelessWidget {
  const _PlainTag({required this.text, this.icon, this.strong = false});
  final String text;
  final IconData? icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: strong ? scheme.primaryContainer : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: strong
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: AppText(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                  color: strong ? scheme.onPrimaryContainer : scheme.onSurface,
                ),
              ),
            ),
          ],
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
        title: const AppText('모집글을 삭제하시겠어요?'),
        content: const AppText(
          '삭제한 글은 복구할 수 없으며 진행 중인 병합 요청은 종료됩니다.'
          '\n참가한 회원이 있다면 참가도 취소됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const AppText('삭제'),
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
        content: AppText(
          ok ? '모집글을 삭제했어요.' : vm.error ?? '삭제하지 못했어요. 다시 시도해주세요.',
        ),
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
        child: AppText('종료되거나 삭제된 모집글입니다. 커뮤니티에서 최신 모집글을 확인해주세요.'),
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
            tooltip: context.tr('모집글 삭제'),
            onPressed: vm.busy ? null : () => _delete(context, post),
            icon: const Icon(Icons.delete_outline),
          ),
      ],
      onBack: () =>
          context.canPop() ? context.pop() : context.go(AppRoutes.community),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DetailPhotoHeader(
            post: post,
            status: post.isDemo
                ? '예시 모집 · 실제 신청 불가'
                : post.merged
                ? '병합 확정 · 모집 종료'
                : post.isMemberPost && post.recruitmentInput != null
                ? (shared ? '회원 등록 · 공용 참가' : '회원 등록 · 기기 내 참가')
                : '${post.sourceLabel} · 참가 신청 준비 중',
          ),
          const SizedBox(height: 14),
          _DetailInfoCard(
            rows: [
              (Icons.schedule, '일시', post.time),
              (Icons.place_outlined, '장소', post.place),
              (Icons.groups_outlined, '인원', post.peopleLabel),
              (Icons.tune, '모집 조건', post.condition),
            ],
          ),
          if (post.attendees.contains(vm.profile?.id) &&
              !post.isDemo &&
              post.recruitmentInput != null) ...[
            const SizedBox(height: 12),
            const AppText('내 운동 캘린더에 자동으로 등록됩니다. 참가 취소·모집 삭제 시 연결된 일정도 제거됩니다.'),
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.me),
              icon: const Icon(Icons.calendar_month),
              label: const AppText('내 캘린더 보기'),
            ),
          ],
          const SizedBox(height: 22),
          const _DetailHeading('소개'),
          const SizedBox(height: 8),
          Text(
            post.isDemo || post.id.startsWith('sample-member-')
                ? context.tr(post.description)
                : post.description,
            style: const TextStyle(height: 1.7),
          ),
          const SizedBox(height: 22),
          const _DetailHeading('준비물'),
          const SizedBox(height: 8),
          AppText(post.equipment),
          if (post.recruitmentInput != null) ...[
            const SizedBox(height: 12),
            if (post.recruitmentInput!.location != null) ...[
              if (post.recruitmentInput!.location!.address.isNotEmpty)
                AppText('주소: ${post.recruitmentInput!.location!.address}'),
              AppText(
                '지도 위치 지정됨 (${post.recruitmentInput!.location!.latitude.toStringAsFixed(5)}, ${post.recruitmentInput!.location!.longitude.toStringAsFixed(5)})',
              ),
            ],
            AppText(
              '병합 허용: ${post.recruitmentInput!.allowMerge ? '예' : '아니오'}',
            ),
            if (post.extraConditions.isNotEmpty)
              AppText('추가 조건: ${post.extraConditions.join(' · ')}'),
          ],
          const SizedBox(height: 24),
          _DetailNotice(
            child: AppText(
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
          ),
          const SizedBox(height: 20),
          const MergeRefreshButton(),
          RecruitmentMergeActions(post: post),
          TextButton(
            onPressed: () =>
                context.go('/community/${AppRoutes.sportId(post.sport)}'),
            child: AppText('${post.sport} 커뮤니티 보기'),
          ),
        ],
      ),
    );
  }
}

/// 상세 화면 맨 위 사진 헤더: 종목 사진 + 상태 태그 + 흰 제목 + 장소.
class _DetailPhotoHeader extends StatelessWidget {
  const _DetailPhotoHeader({required this.post, required this.status});
  final RecruitmentPreview post;
  final String status;

  @override
  Widget build(BuildContext context) {
    final open = !post.merged && isRecruitmentOpen(post, DateTime.now());
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Positioned.fill(
            child: SportPhoto(
              sport: post.sport,
              iconSize: 64,
              variant: SportPhotoVariant.recruitment,
            ),
          ),
          const Positioned.fill(child: PhotoShade(strength: 0.82)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 200),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _GlassTag(
                        text: sportDisplayName(post.sport),
                        icon: sportIcon(post.sport),
                        color: sportColor(post.sport).withValues(alpha: 0.9),
                      ),
                      _GlassTag(
                        text: open ? '모집중' : '마감',
                        color: open
                            ? Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.9)
                            : Colors.black45,
                      ),
                    ],
                  ),
                  const SizedBox(height: 62),
                  _GlassTag(text: status),
                  const SizedBox(height: 10),
                  Text(
                    post.isDemo || post.id.startsWith('sample-member-')
                        ? context.tr(post.title)
                        : post.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.place, size: 15, color: Colors.white70),
                      const SizedBox(width: 4),
                      Expanded(
                        child: AppText(
                          post.place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 일시·장소·인원·조건을 아이콘과 함께 한 줄씩 보여주는 카드.
class _DetailInfoCard extends StatelessWidget {
  const _DetailInfoCard({required this.rows});
  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            for (final (i, (icon, label, value)) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 64,
                      child: AppText(
                        label,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Expanded(
                      child: AppText(
                        value,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 상세 화면 섹션 제목 (왼쪽 파란 막대 + 굵은 글씨).
class _DetailHeading extends StatelessWidget {
  const _DetailHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppText(
            text,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// 안내 문구 상자 (연한 배경 + 정보 아이콘).
class _DetailNotice extends StatelessWidget {
  const _DetailNotice({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 18, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
