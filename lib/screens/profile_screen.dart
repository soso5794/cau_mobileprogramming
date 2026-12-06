import '../league/league_screens.dart';
import '../members/email_verification_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../calendar/workout_calendar.dart';
import '../calendar/workout_event.dart';
import '../members/member_controller.dart';
import '../members/member_models.dart';
import '../members/member_widgets.dart';
import '../models/app_state.dart';
import '../design/photo_cards.dart';
import '../models/sport_icons.dart';
import '../routing/app_routes.dart';
import '../theme/app_theme.dart';
import '../features/workout_tier.dart';
import 'home_shell.dart';

/// 계정별로 내정보/캘린더의 탭과 스크롤 상태를 보존한다.
/// 팀·크루와 가입 신청 현황은 랭킹·팀 탭에서 관리한다.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.openCalendar = false});
  final bool openCalendar;
  @override
  Widget build(BuildContext context) {
    final id = context.watch<AppState>().members.profile?.id;
    return _ProfileTabs(key: ValueKey(id), openCalendar: openCalendar);
  }
}

class _ProfileTabs extends StatefulWidget {
  const _ProfileTabs({super.key, required this.openCalendar});
  final bool openCalendar;

  @override
  State<_ProfileTabs> createState() => _ProfileTabsState();
}

class _ProfileTabsState extends State<_ProfileTabs>
    with SingleTickerProviderStateMixin {
  String? _selectedSport;
  late final TabController _tabs;
  final _scrollStorage = PageStorageBucket();
  final _infoScroll = ScrollController();
  final _calendarScroll = ScrollController();
  int? _lastScrollRequest;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      initialIndex: widget.openCalendar ? 1 : 0,
      vsync: this,
    );
    _tabs.addListener(_updateTab);
  }

  void _updateTab() => setState(() {});

  @override
  void didUpdateWidget(_ProfileTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openCalendar && !oldWidget.openCalendar) _tabs.index = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final request = ProfileScrollRequest.of(context);
    if (_lastScrollRequest != null && request != _lastScrollRequest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final scroll = _tabs.index == 0 ? _infoScroll : _calendarScroll;
        if (scroll.hasClients) {
          scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
    _lastScrollRequest = request;
  }

  @override
  void dispose() {
    _tabs.removeListener(_updateTab);
    _tabs.dispose();
    _infoScroll.dispose();
    _calendarScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final p = vm.profile;
    if (p == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final scale = MediaQuery.textScalerOf(context);
    final tabHeight = 48.0 + (scale.scale(18) - 18).clamp(0, double.infinity);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep full labels and all account actions usable on narrow/large-text views.
        final labelWidth = TextPainter(
          text: const TextSpan(
            text: '내정보캘린더',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          textDirection: Directionality.of(context),
          textScaler: scale,
        )..layout();
        final actionWidth =
            (vm.isOperator ? 0 : 48) +
            (vm.sharedMode ? 48 : 0) +
            (p.isDemo ? 48 : 0) +
            48 +
            40 +
            5;
        final needsSecondRow =
            constraints.maxWidth < labelWidth.width + 40 + actionWidth + 32;
        labelWidth.dispose();
        final tabBar = TabBar(
          controller: _tabs,
          onTap: (index) {
            // Consume the deep-link hint when explicitly leaving the calendar.
            if (index == 0 && widget.openCalendar) {
              context.replace(AppRoutes.me);
            }
          },
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelPadding: const EdgeInsets.symmetric(horizontal: 10),
          labelColor: scheme.primary,
          unselectedLabelColor: scheme.onSurfaceVariant,
          labelStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          indicatorColor: scheme.primary,
          indicatorSize: TabBarIndicatorSize.label,
          indicatorWeight: 3,
          dividerColor: Colors.transparent,
          tabs: [
            Tab(
              key: const Key('profile-tab-info'),
              text: '내정보',
              height: tabHeight,
            ),
            Tab(
              key: const Key('profile-tab-calendar'),
              text: '캘린더',
              height: tabHeight,
            ),
          ],
        );
        return Scaffold(
          appBar: HomeAppBar(
            index: 4,
            title: needsSecondRow ? null : tabBar,
            bottom: needsSecondRow
                ? PreferredSize(
                    preferredSize: Size.fromHeight(tabHeight + 3),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: tabBar,
                    ),
                  )
                : null,
          ),
          body: PageStorage(
            bucket: _scrollStorage,
            child: IndexedStack(
              index: _tabs.index,
              children: [
                _profileContent(context),
                _calendarContent(context, p),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _calendarContent(BuildContext context, MemberProfile p) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        key: const PageStorageKey('profile-calendar-scroll'),
        controller: _calendarScroll,
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          WorkoutCalendar(
            key: ValueKey('calendar-${p.id}'),
            active: _tabs.index == 1,
          ),
          const SizedBox(height: 24),
          const _Heading('운동 기록·도구'),
          _MenuGroup(
            highlightIcons: true,
            items: [
              _MenuItem(
                Icons.directions_run,
                '러닝 기록',
                '나의 러닝 기록과 GPS 경로 보기',
                () => context.push(AppRoutes.runningRecords),
              ),
              _MenuItem(
                Icons.event_note_outlined,
                '주간 운동 계획',
                '이번 주 운동 계획 세우기',
                () => context.push(AppRoutes.planPage),
              ),
              _MenuItem(
                Icons.monitor_heart_outlined,
                '운동 기록·분석',
                '운동 기록과 분석 보기',
                () => context.push(AppRoutes.analysisPage),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  String _clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _answer(MemberProfile p, String sport, String key, String empty) {
    final v = p.answers[sport]?[key];
    return v == null || v.isEmpty ? empty : v;
  }

  /// 아직 내 운동에 없는 종목을 고르면, 그 종목의 추가 정보 입력 화면으로 보낸다.
  Future<void> _addSport(MemberProfile p) async {
    final remaining = memberSports.where((s) => !p.sports.contains(s)).toList();
    if (remaining.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                '추가할 운동을 선택하세요',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('선택하면 그 운동의 실력·횟수 같은 추가 정보를 입력해요.'),
            ),
            for (final s in remaining)
              ListTile(
                key: Key('add-sport-$s'),
                leading: Icon(sportIcon(s), color: sportColor(s)),
                title: Text(s),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      context.push(AppRoutes.setupPath(picked, isNew: true));
    }
  }

  int _weeklyGoal(MemberProfile p) {
    var total = 0;
    for (final s in p.sports) {
      final m = RegExp(r'\d+').firstMatch(p.answers[s]?['frequency'] ?? '');
      if (m != null) total += int.parse(m.group(0)!);
    }
    return total;
  }

  Widget _profileContent(BuildContext context) {
    final app = context.watch<AppState>();
    final vm = app.members;
    final p = vm.profile;
    if (p == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    final sport = p.sports.contains(_selectedSport)
        ? _selectedSport
        : (p.sports.isEmpty
              ? null
              : (p.sports.firstWhere(
                  p.favorites.contains,
                  orElse: () => p.sports.first,
                )));

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const PageStorageKey('profile-info-scroll'),
          controller: _infoScroll,
          primary: false,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _header(context, p, vm.isOperator, scheme),
            if (vm.sharedMode && !p.isDemo && !vm.isOperator)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        vm.emailVerified ? '이메일 인증 완료' : '이메일 인증이 필요해요',
                        key: const Key('email-verification-status'),
                      ),
                      if (!vm.emailVerified) ...[
                        const Text(
                          '기존 계정과 운동 기록은 유지됩니다. 이메일 인증으로 주소 소유를 확인해주세요.',
                        ),
                        OutlinedButton(
                          onPressed: vm.busy
                              ? null
                              : () => showEmailVerificationDialog(
                                  context,
                                  email: p.email,
                                  title: '내 이메일 인증',
                                  description: '가입한 이메일로 받은 인증번호를 입력해주세요.',
                                  onSubmit: vm.confirmEmailVerification,
                                ),
                          child: const Text('내 이메일 인증하기'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            _stats(context, p, scheme),
            const SizedBox(height: 14),
            _tierCard(context, p, scheme),
            const SizedBox(height: 24),
            const _Heading('내 운동 프로필'),
            _sportProfile(context, p, sport, vm, scheme),
            const SizedBox(height: 16),
            _weekSummary(context, p, scheme),
            const SizedBox(height: 16),
            // 팀·대회 관리는 랭킹·팀 탭으로 이동했다.
            TextButton.icon(
              onPressed: () => openLeague(context, kind: 'activity'),
              icon: const Icon(Icons.history),
              label: const Text('전체 운동 이력'),
            ),
            MemberError(vm),
            const SizedBox(height: 24),
            const _Heading('내 활동'),
            _MenuGroup(
              items: [
                _MenuItem(
                  Icons.smart_toy_outlined,
                  'AI 운동 도우미',
                  '운동 질문과 훈련 방법 상담',
                  () => context.push(AppRoutes.aiPage),
                ),
                if (vm.isOperator)
                  _MenuItem(
                    Icons.admin_panel_settings_outlined,
                    '운영 관리',
                    '회원정보 · 일정 · 랭킹 · 모집글',
                    () => context.push(AppRoutes.admin),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const _Heading('나만 보는 설정'),
            _MenuGroup(
              items: [
                _MenuItem(
                  Icons.place_outlined,
                  '시간·장소 선호',
                  [p.common['times'], p.common['region']]
                          .where((e) => e != null && e.isNotEmpty)
                          .join(' · ')
                          .isEmpty
                      ? '선호 시간대와 지역을 설정해보세요'
                      : [
                          p.common['times'],
                          p.common['region'],
                        ].where((e) => e != null && e.isNotEmpty).join(' · '),
                  () => context.push(AppRoutes.editProfile),
                ),
                _MenuItem(
                  Icons.person_outline,
                  '기본 정보·공개 범위',
                  '알림 · 화면 테마 · 계정',
                  () => context.push(AppRoutes.settings),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              key: const Key('logout'),
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              onPressed: vm.busy
                  ? null
                  : () async {
                      await vm.logout();
                    },
              icon: const Icon(Icons.logout),
              label: const Text('로그아웃'),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────── 프로필 헤더 ─────────────
  Widget _header(
    BuildContext context,
    MemberProfile p,
    bool isOperator,
    ColorScheme scheme,
  ) {
    final bio = p.common['bio'];
    final coverSport = p.sports.isEmpty ? '런닝' : p.sports.first;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 대표 종목 사진 띠 (관심 종목이 없으면 러닝 사진)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 76,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SportPhoto(sport: coverSport, iconSize: 36),
                  const PhotoShade(strength: 0.7),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        'MY PROFILE · ${sportDisplayName(coverSport)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.primary, width: 2.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(
                      Icons.person_rounded,
                      size: 38,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.nickname,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOperator
                          ? '운영자 · 관리 권한'
                          : p.isDemo
                          ? 'DEMO · 가상 운동 메이트'
                          : '로컬 프로토타입 계정',
                      style: TextStyle(color: scheme.primary, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in p.sports) _SportPill(sport: s),
                        if (p.sports.isEmpty)
                          const Text(
                            '운동을 선택해주세요',
                            style: TextStyle(fontSize: 13),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(bio != null && bio.isNotEmpty ? bio : '자기소개를 작성하고 나를 알려주세요.'),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('edit-profile'),
            onPressed: () => context.push(AppRoutes.editProfile),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(
              p.onboarding == 'complete' ? '프로필 편집' : '운동 프로필 이어서 설정',
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── 참여 / 완료 ─────────────
  Widget _stats(BuildContext context, MemberProfile p, ColorScheme scheme) {
    final joined = context.watch<AppState>().calendarEvents.length;
    final done = context
        .watch<AppState>()
        .calendarEvents
        .where((e) => e.completed)
        .length;
    Widget cell(String label, int n) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(label, style: const TextStyle(fontSize: 13))),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '$n회',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
        color: Theme.of(context).brightness == Brightness.dark
            ? scheme.surfaceContainerHigh
            : Colors.white,
      ),
      child: Row(
        children: [
          cell('참여', joined),
          Container(width: 1, height: 24, color: scheme.outlineVariant),
          cell('완료', done),
        ],
      ),
    );
  }

  Widget _tierCard(
    BuildContext context,
    MemberProfile profile,
    ColorScheme scheme,
  ) {
    final xp = profile.tierExperiencePoints;
    final tier = WorkoutTier.forXp(xp);
    final next = WorkoutTier.nextForXp(xp);
    final progress = WorkoutTier.progressForXp(xp);
    return Card(
      key: const Key('personal-tier-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: tier.color.withAlpha(28),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tier.color.withAlpha(170),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    Icons.military_tech_rounded,
                    size: 34,
                    color: tier.color,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '나의 운동 티어',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        tier.displayName,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: tier.color,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                      Text(
                        profile.isDemo
                            ? '시연용 누적 경험치 · $xp XP'
                            : '$xp XP · QR 인증 ${profile.verifiedSessionIds.length}회',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.trending_up_rounded),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    next == null ? '최고 티어 달성!' : '다음 티어 · ${next.displayName}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    next == null ? 'MAX' : '${WorkoutTier.xpToNext(xp)} XP 남음',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                color: tier.color,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              next == null
                  ? '모든 단계를 돌파했어요.'
                  : '${tier.minimumXp} XP에서 ${next.minimumXp} XP까지 성장 중이에요.',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _showTierGuide(context, xp),
                icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                label: const Text('전체 티어 보기'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTierGuide(BuildContext context, int xp) {
    final currentIndex = WorkoutTier.indexForXp(xp);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * .72,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                '티어 등급표',
                style: Theme.of(sheetContext).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '브론즈부터 챌린저까지 5개 티어, 각 티어는 V~I 5단계예요. 다른 회원의 참가 인증이 완료된 경우에만 경험치를 얻어요.',
              ),
              const SizedBox(height: 14),
              for (var index = 0; index < WorkoutTier.all.length; index++)
                Builder(
                  builder: (context) {
                    final tier = WorkoutTier.all[index];
                    final isCurrent = index == currentIndex;
                    return Card(
                      color: isCurrent ? tier.color.withAlpha(24) : null,
                      child: ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tier.color.withAlpha(28),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.military_tech_rounded,
                            color: tier.color,
                            size: 28,
                          ),
                        ),
                        title: Text(
                          tier.displayName,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: tier.color,
                          ),
                        ),
                        subtitle: Text(
                          '${tier.minimumXp} XP부터 · ${tier.description}',
                        ),
                        trailing: isCurrent
                            ? const Chip(label: Text('현재'))
                            : null,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── 내 운동 프로필 (종목 토글 + 요약) ─────────────
  Widget _sportProfile(
    BuildContext context,
    MemberProfile p,
    String? sport,
    MemberController vm,
    ColorScheme scheme,
  ) {
    if (sport == null) {
      return SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('아직 선택한 운동이 없어요. 프로필을 설정해보세요.'),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('add-sport'),
              onPressed: () => _addSport(p),
              icon: const Icon(Icons.add),
              label: const Text('운동 추가하기'),
            ),
          ],
        ),
      );
    }
    final color = sportColor(sport);
    final tier = WorkoutTier.forXp(p.tierExperiencePoints);
    final skill = _answer(p, sport, 'skill', '미설정');
    final isRunning = sport == '런닝';
    final detail = isRunning
        ? '페이스 ${_answer(p, sport, 'pace', '미설정')} /km · ${_answer(p, sport, 'distance', '거리 미설정')}'
        : '포지션 ${_answer(p, sport, 'positions', '미설정')} · 선수 경험 ${_answer(p, sport, 'playerBackground', '미응답')} (자기 신고)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final s in p.sports)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: s == p.sports.last ? 0 : 8),
                  child: _SportToggle(
                    key: Key('sport-toggle-$s'),
                    sport: s,
                    selected: s == sport,
                    onTap: () => setState(() => _selectedSport = s),
                  ),
                ),
              ),
            if (memberSports.any((s) => !p.sports.contains(s)))
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Tooltip(
                  message: '운동 추가',
                  child: InkWell(
                    key: const Key('add-sport'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _addSport(p),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        border: Border.all(color: scheme.primary),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.add, color: scheme.primary),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withAlpha(110),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(sportIcon(sport), color: color, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${_answer(p, sport, 'frequency', '횟수 미설정')} · '
                      '1회 ${_answer(p, sport, 'duration', '시간 미설정')}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('favorite-$sport'),
                    tooltip: p.favorites.contains(sport)
                        ? '즐겨찾기 해제'
                        : '즐겨찾기 추가',
                    onPressed: vm.busy ? null : () => vm.toggleFavorite(sport),
                    icon: Icon(
                      p.favorites.contains(sport)
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(detail, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              _InfoRow(
                icon: Icons.bar_chart_rounded,
                text: '현재 실력: $skill · 자기평가',
              ),
              const SizedBox(height: 6),
              _InfoRow(
                icon: Icons.emoji_events_outlined,
                text: '현재 티어: ${tier.displayName} · QR 운동 인증으로 상승',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      context.push('/sports/${AppRoutes.sportId(sport)}/setup'),
                  child: const Text('종목 프로필 수정'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────── 추가 기능: 이번 주 운동 + 다음 일정 ─────────────
  Widget _weekSummary(
    BuildContext context,
    MemberProfile p,
    ColorScheme scheme,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final week = context
        .watch<AppState>()
        .calendarEvents
        .where((e) => !e.start.isBefore(weekStart) && e.start.isBefore(weekEnd))
        .toList();
    final done = week.where((e) => e.completed).toList();
    final minutes = done.fold<int>(0, (sum, e) => sum + e.minutes);
    final goal = _weeklyGoal(p) > 0 ? _weeklyGoal(p) : week.length;
    final progress = goal == 0 ? 0.0 : (done.length / goal).clamp(0.0, 1.0);

    final upcoming =
        context
            .watch<AppState>()
            .calendarEvents
            .where((e) => !e.completed && e.end.isAfter(now))
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final next = upcoming.isEmpty ? null : upcoming.first;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            icon: Icons.local_fire_department_outlined,
            text: '이번 주 운동',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  goal == 0
                      ? '이번 주 일정이 아직 없어요'
                      : '${done.length} / $goal회 완료 · 총 $minutes분',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (goal > 0 && done.length >= goal)
                Icon(Icons.check_circle, color: scheme.primary, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              key: const Key('weekly-progress'),
              value: progress,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            goal == 0 ? '캘린더에 운동 일정을 추가해보세요.' : '목표는 종목 프로필의 주간 운동 횟수 기준이에요.',
            style: const TextStyle(fontSize: 12),
          ),
          const Divider(height: 24),
          if (next == null)
            const Row(
              children: [
                Icon(Icons.event_available_outlined, size: 20),
                SizedBox(width: 8),
                Expanded(child: Text('예정된 운동이 없어요. 캘린더 탭에서 추가해보세요.')),
              ],
            )
          else
            _nextEvent(next, today, scheme),
        ],
      ),
    );
  }

  Widget _nextEvent(WorkoutEvent e, DateTime today, ColorScheme scheme) {
    final day = DateTime(e.start.year, e.start.month, e.start.day);
    final diff = day.difference(today).inDays;
    final dday = diff <= 0 ? '오늘' : 'D-$diff';
    return Row(
      key: const Key('next-event'),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            dday,
            style: TextStyle(
              color: scheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('다음 일정', style: TextStyle(fontSize: 12)),
              Text(
                e.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                '${e.start.month}월 ${e.start.day}일 (${_weekdays[e.start.weekday - 1]}) '
                '${_clock(e.start)} · ${e.minutes}분 · ${e.sport}'
                '${e.place.isEmpty ? '' : ' · ${e.place}'}',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────── 작은 위젯들 ─────────────
class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}

class _SportPill extends StatelessWidget {
  const _SportPill({required this.sport});
  final String sport;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(sportIcon(sport), size: 16, color: sportColor(sport)),
        const SizedBox(width: 4),
        Text(sport, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}

class _SportToggle extends StatelessWidget {
  const _SportToggle({
    super.key,
    required this.sport,
    required this.selected,
    required this.onTap,
  });
  final String sport;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: sport,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: selected ? scheme.primary : null,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                sportIcon(sport),
                size: 18,
                color: selected ? scheme.onPrimary : sportColor(sport),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  sport,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: selected ? scheme.onPrimary : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
    ],
  );
}

class _MenuItem {
  const _MenuItem(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.items, this.highlightIcons = false});
  final List<_MenuItem> items;
  final bool highlightIcons;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? scheme.surfaceContainerHigh : Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            ListTile(
              leading: highlightIcons
                  ? Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withAlpha(130),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(items[i].icon, color: scheme.primary),
                    )
                  : Icon(items[i].icon, color: scheme.primary),
              title: Text(
                items[i].title,
                style: highlightIcons
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
              subtitle: Text(items[i].subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: items[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}
