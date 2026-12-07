import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../calendar/workout_event.dart';
import '../community/community_data.dart';
import '../design/photo_cards.dart';
import '../design/app_bar_scroll_view.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import '../ranking/ranking_widgets.dart' show medalColors;
import '../theme/app_theme.dart';

List<WorkoutEvent> upcomingEvents(List<WorkoutEvent> events, DateTime now) =>
    (events.where((e) => !e.completed && e.end.isAfter(now)).toList()
          ..sort((a, b) => a.start.compareTo(b.start)))
        .take(2)
        .toList();

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    final scheme = Theme.of(context).colorScheme;
    final events = upcomingEvents(
      context.watch<AppState>().calendarEvents,
      DateTime.now(),
    );
    final posts = recommendedRecruitments(
      app.selectedSports,
      profile?.favorites ?? {},
      source: app.members.operations.posts,
    );
    // 사진 타일 표시 순서는 고정하되 관심 종목 및 추천 순서는 유지한다.
    const tileSports = _homeSports;
    final now = DateTime.now();
    int openCount(String sport) => app.members.operations.posts
        .where(
          (p) =>
              p.sport == sport &&
              (p.recruitmentInput?.end.isAfter(now) ?? true),
        )
        .length;
    final heroSport = app.selectedSports.isEmpty
        ? '런닝'
        : app.selectedSports.first;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: AppBarScrollView(
          key: const PageStorageKey('home-dashboard'),
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            36 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // ── 1. 큰 사진 배너: 인사 + 러닝 시작 / 모집 찾기 ──
            PhotoHeroBanner(
              sport: heroSport,
              overline: '${app.userName ?? ''}님, 반가워요',
              title: '오늘도 함께,\n한 걸음.',
              subtitle: app.selectedSports.isEmpty
                  ? '함께할 운동을 골라보세요'
                  : '관심 종목 ${app.selectedSports.length}개 · 함께할 메이트 찾기',
              actions: [
                PhotoPillButton(
                  key: const Key('home-start-running'),
                  icon: Icons.directions_run_rounded,
                  label: app.runningSession.hasDraft ? '진행 중인 러닝 확인' : '러닝 시작',
                  onPressed: () => context.push(AppRoutes.runningSession),
                ),
                PhotoPillButton(
                  key: const Key('home-community'),
                  filled: false,
                  icon: Icons.groups_rounded,
                  label: '모집 찾기',
                  onPressed: () => context.go(AppRoutes.community),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ── 2. 종목 사진 타일: 누르면 그 종목 커뮤니티로 바로 이동 ──
            const PhotoSectionHeading(
              overline: 'SPORTS',
              title: '어떤 운동을 함께할까요?',
            ),
            LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  for (var i = 0; i < tileSports.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: SportPhotoTile(
                        key: Key('home-sport-${tileSports[i]}'),
                        sport: tileSports[i],
                        variant: SportPhotoVariant.homeTile,
                        caption: '모집 ${openCount(tileSports[i])}개',
                        highlighted: app.selectedSports.contains(tileSports[i]),
                        aspectRatio: constraints.maxWidth >= 600 ? 1.35 : 0.82,
                        onTap: () => context.go(
                          '${AppRoutes.community}/${AppRoutes.sportId(tileSports[i])}',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),

            // ── 3. 이번 주 TOP 3 · 다가오는 일정 ──
            LayoutBuilder(
              builder: (context, constraints) {
                final ranking = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PhotoSectionHeading(
                      overline: 'RANKING',
                      title: '이번 주 TOP 3',
                      action: '전체 랭킹',
                      onAction: () => context.go(AppRoutes.ranking),
                    ),
                    const RankingSpotlight(),
                  ],
                );
                final schedule = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PhotoSectionHeading(
                      overline: 'SCHEDULE',
                      title: '다가오는 일정',
                      action: '내 캘린더',
                      onAction: () => context.go(AppRoutes.me),
                    ),
                    if (events.isEmpty)
                      SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.event_available_outlined,
                              color: scheme.primary,
                              size: 30,
                            ),
                            const SizedBox(height: 12),
                            const AppText(
                              '다가오는 운동 일정이 없어요.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 6),
                            const AppText('캘린더에 다음 운동을 계획해보세요.'),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              key: const Key('home-add-schedule'),
                              onPressed: () => context.go(AppRoutes.me),
                              child: const AppText('일정 추가하러 가기'),
                            ),
                          ],
                        ),
                      ),
                    for (final event in events)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ScheduleCard(event: event),
                      ),
                  ],
                );
                if (constraints.maxWidth < 760) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [ranking, const SizedBox(height: 24), schedule],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: ranking),
                    const SizedBox(width: 24),
                    Expanded(child: schedule),
                  ],
                );
              },
            ),
            const SizedBox(height: 28),

            // ── 4. 나에게 맞는 모집: 왼쪽 사진 · 오른쪽 정보 카드 ──
            PhotoSectionHeading(
              overline: 'FOR YOU · 관심 종목 기준 · 즐겨찾는 운동 우선',
              title: '나에게 맞는 모집',
              action: '커뮤니티',
              onAction: () => context.go(AppRoutes.community),
            ),
            if (posts.isEmpty)
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      app.selectedSports.isEmpty
                          ? '관심 종목을 고르면 모집글을 추천해요.'
                          : '선택한 종목의 추천 모집글이 아직 없어요.',
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.community),
                      child: const AppText('커뮤니티 둘러보기'),
                    ),
                  ],
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  children: [
                    for (final post in posts)
                      SizedBox(
                        width: width,
                        child: PhotoListCard(
                          inkKey: Key('recruitment-${post.id}'),
                          sport: post.sport,
                          variant: SportPhotoVariant.recruitment,
                          overline:
                              '${sportDisplayName(post.sport)} · ${post.sourceLabel}',
                          title: post.title,
                          chips: [
                            (Icons.schedule_rounded, post.time),
                            (Icons.group_outlined, post.peopleLabel),
                          ],
                          footer: post.place,
                          onTap: () =>
                              context.push('/community/posts/${post.id}'),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // ── 5. 어두운 안내 띠: 근처 코트 찾기 / 모집글 쓰기 ──
            InkBand(
              overline: 'FIND YOUR COURT',
              title: '근처에서 같이 운동할 곳 찾기',
              actions: [
                PhotoPillButton(
                  key: const Key('home-find-courts'),
                  icon: Icons.map_outlined,
                  label: '지도에서 코트 찾기',
                  onPressed: () => context.go(AppRoutes.map),
                ),
                PhotoPillButton(
                  key: const Key('home-community-browse'),
                  filled: false,
                  icon: Icons.campaign_outlined,
                  label: '모집글 둘러보기',
                  onPressed: () => context.go(AppRoutes.community),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 홈 종목 타일에 항상 보여줄 기본 종목 (사진이 있는 종목)
const _homeSports = ['농구', '런닝', '축구'];

class DashboardHeading extends StatelessWidget {
  const DashboardHeading({
    super.key,
    required this.title,
    required this.action,
    required this.onTap,
  });
  final String title, action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        AppText(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        TextButton(onPressed: onTap, child: AppText(action)),
      ],
    ),
  );
}

class RankingSpotlight extends StatefulWidget {
  const RankingSpotlight({super.key});
  @override
  State<RankingSpotlight> createState() => _RankingSpotlightState();
}

class _RankingSpotlightState extends State<RankingSpotlight> {
  Timer? _timer;
  int _index = 0;
  bool _paused = false;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted &&
          !_paused &&
          TickerMode.valuesOf(context).enabled &&
          !MediaQuery.disableAnimationsOf(context)) {
        final count = context
            .read<AppState>()
            .members
            .operations
            .rankings
            .length
            .clamp(0, 3);
        if (count > 0) setState(() => _index = (_index + 1) % count);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = context
        .watch<AppState>()
        .members
        .operations
        .sortedRankings
        .take(3)
        .toList();
    if (entries.isEmpty) {
      return const SectionCard(child: AppText('아직 등록된 랭킹이 없어요.'));
    }
    final index = _index % entries.length;
    final entry = entries[index];
    final row = (entry.name, '이번 주 ${entry.count}회', '${index + 1}');
    final medal = medalColors(index + 1)!;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppText(
                entry.isDemo ? '주간 활동 랭킹 · 예시' : '주간 활동 랭킹 · 운영자 입력',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              IconButton(
                tooltip: context.tr(_paused ? '랭킹 자동 전환 재생' : '랭킹 자동 전환 일시정지'),
                onPressed: () => setState(() => _paused = !_paused),
                icon: Icon(
                  _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
              ),
            ],
          ),
          InkWell(
            key: const Key('home-ranking'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.go(AppRoutes.ranking),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: medal.$2,
                    child: AppText(
                      '${row.$3}위',
                      style: TextStyle(
                        color: const Color(0xFF171717),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Column(
                        key: ValueKey(_index),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            row.$1,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 5),
                          AppText(row.$2),
                        ],
                      ),
                    ),
                  ),
                  Icon(Icons.emoji_events_outlined, color: medal.$1),
                ],
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < entries.length; i++)
                IconButton(
                  tooltip: context.tr('${i + 1}위 보기'),
                  onPressed: () => setState(() => _index = i),
                  icon: Icon(
                    index == i ? Icons.circle : Icons.circle_outlined,
                    size: 10,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String scheduleTime(WorkoutEvent event) =>
    '${event.start.month}/${event.start.day} · ${event.start.hour.toString().padLeft(2, '0')}:${event.start.minute.toString().padLeft(2, '0')}';

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.event});
  final WorkoutEvent event;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: Key('home-event-${event.id}'),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (sheetContext) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                event.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              AppText(
                '${event.sport} · ${scheduleTime(event)} · ${event.minutes}분',
              ),
              const SizedBox(height: 12),
              AppText(event.place.isEmpty ? '장소 미정' : event.place),
              if (event.notes.isNotEmpty) ...[
                const SizedBox(height: 16),
                AppText(event.notes),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.go(AppRoutes.me);
                },
                child: const AppText('캘린더에서 관리'),
              ),
            ],
          ),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 왼쪽 날짜 블록 (월 / 일 / 요일)
            ColoredBox(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: SizedBox(
                width: 72,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText(
                        '${event.start.month}월',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      AppText(
                        '${event.start.day}',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      AppText(
                        const [
                          '월',
                          '화',
                          '수',
                          '목',
                          '금',
                          '토',
                          '일',
                        ][event.start.weekday - 1],
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppText(
                      scheduleTime(event),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      event.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      '${event.sport} · ${event.place.isEmpty ? '장소 미정' : event.place}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
