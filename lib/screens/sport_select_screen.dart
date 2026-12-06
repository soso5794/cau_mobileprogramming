import '../theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../community/community_data.dart';
import '../design/photo_cards.dart';
import '../community/community_navigation.dart';
import '../community/sport_photo_strip.dart';
import '../features/mate_matching_screen.dart';
import '../community/recruitment_card.dart';
import '../community/recruitment_matcher.dart';
import '../community/my_group_history.dart';
import '../group_merge/merge_model.dart';
import '../group_merge/merge_screen.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import '../recruitment/sport_fields.dart';
import '../routing/app_routes.dart';

/// Single discovery page; the old sport links open the same page prefiltered.
class SportSelectScreen extends StatelessWidget {
  const SportSelectScreen({super.key, this.initialSport});
  final String? initialSport;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return _Discovery(
      key: ValueKey('${app.loginId}:$initialSport'),
      initialSport: initialSport,
    );
  }
}

class _Discovery extends StatefulWidget {
  const _Discovery({super.key, this.initialSport});
  final String? initialSport;
  @override
  State<_Discovery> createState() => _DiscoveryState();
}

class _DiscoveryState extends State<_Discovery> {
  bool _showMine = false;
  bool _showMates = false;
  bool _showFilters = false;
  String? _sport;
  DateTime? _date;
  final _values = <String, String>{};
  static const _specific = {
    '모집 포지션',
    '목표 페이스',
    '목표 거리',
    '경기 방식',
    '운동 방식',
    '작성자 실력',
    '작성자 선수 경험',
    '작성자 주발',
    '작성자 선호 형태',
  };
  @override
  void initState() {
    super.initState();
    _sport = widget.initialSport;
  }

  void _chooseSport(String? value) => setState(() {
    _sport = value;
    _values.removeWhere((k, _) => _specific.contains(k));
  });
  Future<void> _options(String key, List<String> values) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(key, style: Theme.of(context).textTheme.titleLarge),
            for (final value in ['', ...values])
              ListTile(
                title: Text(value.isEmpty ? '전체' : value),
                trailing: (_values[key] ?? '') == value
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (mounted && chosen != null)
      setState(() {
        if (chosen.isEmpty) {
          _values.remove(key);
        } else {
          _values[key] = chosen;
        }
      });
  }

  Future<void> _textFilter(String key, String? suggested) async {
    var draft = _values[key] ?? '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(key),
        content: TextFormField(
          initialValue: draft,
          onChanged: (v) => draft = v,
          decoration: InputDecoration(
            hintText: suggested?.isNotEmpty == true ? suggested : '검색어 입력',
          ),
          maxLength: 120,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('전체'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: const Text('적용'),
          ),
        ],
      ),
    );
    if (mounted && value != null)
      setState(() {
        if (value.isEmpty) {
          _values.remove(key);
        } else {
          _values[key] = value;
        }
      });
  }

  Widget _chip(String key, VoidCallback onTap) => InputChip(
    label: Text(_values.containsKey(key) ? '$key: ${_values[key]}' : key),
    selected: _values.containsKey(key),
    onPressed: onTap,
    onDeleted: _values.containsKey(key)
        ? () => setState(() => _values.remove(key))
        : null,
    avatar: _values.containsKey(key)
        ? null
        : const Icon(Icons.expand_more, size: 16),
  );

  Future<void> _create() async {
    final sport =
        (_showMine ? null : _sport) ??
        await showModalBottomSheet<String>(
          context: context,
          builder: (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ListTile(title: Text('모집 종목 선택')),
                for (final s in RecruitmentMatcher.sports)
                  ListTile(
                    leading: Icon(sportIcon(s), color: sportColor(s)),
                    title: Text(s),
                    onTap: () => Navigator.pop(context, s),
                  ),
              ],
            ),
          ),
        );
    if (!mounted || sport == null) return;
    context.push(AppRoutes.recruitmentCreate(sport));
  }

  Widget _myCard(
    RecruitmentPreview p, {
    required bool own,
    required DateTime now,
  }) {
    final vm = context.watch<AppState>().members;
    final input = p.recruitmentInput!;
    final canMerge = own && isShortGroup(p, now);
    final requests = vm.operations.mergeRequests
        .where(
          (r) =>
              r.requiredIds.contains(vm.profile?.id) &&
              (r.postIds.contains(p.id) || p.id == 'merged-${r.id}'),
        )
        .toList();
    final pending = requests.where((r) => r.state == 'pending').length;
    final status = p.merged
        ? '병합 확정'
        : !input.start.isAfter(now)
        ? '운동 진행 시간'
        : own
        ? (p.attendees.length >= input.maxPeople ? '모집 완료' : '모집 중')
        : '참가 신청 완료';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              key: Key('my-group-${p.id}'),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: SportPhoto(
                    sport: p.sport,
                    variant: SportPhotoVariant.recruitment,
                  ),
                ),
              ),
              title: Text(p.title),
              subtitle: Text(
                '$status · ${p.peopleLabel}\n${p.time}\n${p.place}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/community/posts/${p.id}'),
            ),
            if (own && !p.merged) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (p.attendees.length / input.maxPeople)
                    .clamp(0.0, 1.0)
                    .toDouble(),
              ),
              if (canMerge)
                FilledButton.tonalIcon(
                  key: Key('my-merge-${p.id}'),
                  onPressed: () => openMergeRecommendations(context, p.id),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('모집글 병합'),
                ),
              if (!canMerge &&
                  input.allowMerge &&
                  input.location == null &&
                  input.start.isAfter(now))
                const Text('병합 추천에는 지도 위치가 필요해요.'),
            ],
            if (requests.isNotEmpty)
              OutlinedButton.icon(
                key: Key('my-merge-inbox-${p.id}'),
                onPressed: () => openMergeInbox(context, postId: p.id),
                icon: const Icon(Icons.inbox_outlined),
                label: Text(pending > 0 ? '병합 요청 $pending개' : '병합 내역'),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _myGroups(AppState app, DateTime now) {
    final vm = app.members;
    final id = vm.profile?.id;
    if (id == null) return [const Text('로그인 후 내 모임을 확인할 수 있어요.')];
    final own = MyGroupHistory.upcoming(
      vm.operations.posts,
      id,
      now,
      own: true,
    );
    final joined = MyGroupHistory.upcoming(
      vm.operations.posts,
      id,
      now,
      own: false,
    );
    final visibleIds = {...own.map((p) => p.id), ...joined.map((p) => p.id)};
    final unmatched = vm.operations.mergeRequests.any(
      (r) =>
          r.requiredIds.contains(id) &&
          !r.postIds.any(visibleIds.contains) &&
          !visibleIds.contains('merged-${r.id}'),
    );
    return [
      Text(
        '내가 만든 모집글',
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      if (own.isEmpty) const ListTile(title: Text('예정된 내 모집글이 없어요.')),
      for (final p in own) _myCard(p, own: true, now: now),
      const Divider(height: 24),
      Text(
        '내가 참여한 모집글',
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      const Text('참가 신청한 예정·진행 중 모임', style: TextStyle(fontSize: 12)),
      const SizedBox(height: 8),
      if (joined.isEmpty) const ListTile(title: Text('참가 신청한 예정 모임이 없어요.')),
      for (final p in joined) _myCard(p, own: false, now: now),
      if (unmatched)
        TextButton.icon(
          onPressed: () => openMergeInbox(context),
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('종료된 모임의 병합 요청 및 내역'),
        ),
      const Divider(height: 24),
      ListTile(
        key: const Key('my-workout-history'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history),
        title: const Text('이전 운동 내역'),
        subtitle: const Text('최근 30일'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const MyWorkoutHistoryScreen(),
          ),
        ),
      ),
    ];
  }

  Widget _sectionHeading(String title, String subtitle, {Widget? action}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        if (action != null) action,
      ],
    );
  }

  Widget _dateSection(DateTime now, List<DateTime> days, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          '운동 날짜',
          _date == null
              ? '날짜를 선택하지 않으면 모든 일정이 표시돼요.'
              : '${_date!.year}년 ${_date!.month}월 ${_date!.day}일 선택됨',
          action: TextButton.icon(
            key: const Key('match-other-date'),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                firstDate: DateTime(now.year, now.month, now.day),
                lastDate: DateTime(now.year + 2, 12, 31),
                initialDate: _date ?? now,
              );
              if (mounted && picked != null) setState(() => _date = picked);
            },
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.calendar_month_rounded, size: 15),
            label: const Text('날짜 선택', style: TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 48,
          child: ListView.separated(
            key: const Key('community-date-strip'),
            scrollDirection: Axis.horizontal,
            itemCount: days.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 4),
            itemBuilder: (context, index) {
              final isAll = index == 0;
              final day = isAll ? null : days[index - 1];
              final selected = isAll
                  ? _date == null
                  : _date != null && RecruitmentMatcher.sameDay(day!, _date!);
              final dayColor = selected
                  ? (isAll ? scheme.onPrimary : scheme.onSurface)
                  : day?.weekday == DateTime.sunday
                  ? scheme.error
                  : day?.weekday == DateTime.saturday
                  ? Colors.blue.shade600
                  : scheme.onSurface;
              return Semantics(
                button: true,
                selected: selected,
                label: isAll
                    ? '전체 날짜'
                    : '${day!.month}월 ${day.day}일 ${AppState.weekdays[day.weekday - 1]}요일',
                child: InkWell(
                  key: isAll
                      ? const Key('match-all-dates')
                      : Key('match-date-${day!.year}-${day.month}-${day.day}'),
                  borderRadius: BorderRadius.circular(9),
                  onTap: () =>
                      setState(() => _date = isAll || selected ? null : day),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 48,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? (isAll ? scheme.primary : AppTheme.selectionLime)
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: selected
                            ? scheme.primary
                            : scheme.outlineVariant.withAlpha(120),
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: scheme.primary.withAlpha(28),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    // 큰 글씨에서도 50px 칸 안에 들어가도록 내용만 비율대로 줄인다
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAll ? '전체' : '${day!.month}.${day.day}',
                            maxLines: 1,
                            style: TextStyle(
                              color: dayColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAll ? '날짜' : AppState.weekdays[day!.weekday - 1],
                            style: TextStyle(
                              color: dayColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterPanel({
    required Map<String, List<String>> options,
    required AppState app,
    required RecruitmentFilter filter,
    required ColorScheme scheme,
  }) {
    final profile = app.members.profile;
    final count = _values.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withAlpha(135)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const Key('match-filter-toggle'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _showFilters = !_showFilters),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      color: scheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // 큰 글씨에서 배지와 함께 줄이 넘치지 않게 말줄임
                            Flexible(
                              child: Text(
                                '상세 조건',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$count',
                                  style: TextStyle(
                                    color: scheme.onPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          count > 0
                              ? '조건 $count개 적용 중'
                              : '지역 · 장소 · 시간 · 운동 강도 등',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (filter.active)
                    TextButton(
                      key: const Key('match-reset'),
                      onPressed: () => setState(() {
                        _sport = null;
                        _date = null;
                        _values.clear();
                      }),
                      child: const Text('초기화'),
                    ),
                  Icon(
                    _showFilters
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_showFilters) ...[
            const SizedBox(height: 13),
            Divider(height: 1, color: scheme.outlineVariant.withAlpha(125)),
            const SizedBox(height: 13),
            Wrap(
              spacing: 7,
              runSpacing: 1,
              children: [
                _chip('지역', () => _textFilter('지역', profile?.common['region'])),
                _chip('장소', () => _textFilter('장소', profile?.common['place'])),
                for (final entry in options.entries)
                  _chip(entry.key, () => _options(entry.key, entry.value)),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              '작성자 조건은 공개 운동 프로필을 기준으로 적용돼요. 종목별 조건은 종목을 선택하면 추가로 표시됩니다.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vm = app.members;
    final profile = vm.profile;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final posts = vm.operations.posts;
    final filter = RecruitmentFilter(
      sport: _sport,
      date: _date,
      values: _values,
    );
    final results = RecruitmentMatcher.search(
      posts: posts,
      filter: filter,
      me: profile,
      profiles: vm.matchingProfiles,
      now: now,
    );
    final days = List.generate(
      14,
      (i) => DateTime(now.year, now.month, now.day + i),
    );
    final specific = sportFields[_sport] ?? const <String, List<String>>{};
    final options = <String, List<String>>{
      '시간대': RecruitmentMatcher.times,
      '운동 시간': RecruitmentMatcher.durations,
      '운동 강도': const ['가볍게', '보통', '강하게'],
      '작성자 운동 목적': RecruitmentMatcher.purposes,
      '작성자 운동 횟수': RecruitmentMatcher.frequencies,
      if (_sport == '농구' || _sport == '축구') ...{
        '작성자 실력': RecruitmentMatcher.skills,
        '작성자 선수 경험': RecruitmentMatcher.backgrounds,
      },
      ...specific,
      if (_sport == '축구') ...{
        '작성자 선호 형태': const ['축구', '풋살', '둘 다'],
        if (!vm.sharedMode) '작성자 주발': const ['오른발', '왼발', '양발'],
      },
    };

    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _showMates
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom:
                    (MediaQuery.paddingOf(context).bottom -
                            MediaQuery.viewPaddingOf(context).bottom)
                        .clamp(0.0, double.infinity)
                        .toDouble(),
              ),
              child: SizedBox(
                width: 58,
                height: 58,
                child: FloatingActionButton(
                  key: const Key('recruitment-create'),
                  heroTag: null,
                  shape: const CircleBorder(),
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  tooltip: '모집글 작성',
                  onPressed: _create,
                  child: const Icon(Icons.add_rounded, size: 27),
                ),
              ),
            ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            children: [
              CommunityCategories(
                showMates: _showMates,
                onChanged: (value) => setState(() => _showMates = value),
              ),
              Expanded(
                child: IndexedStack(
                  index: _showMates ? 1 : 0,
                  children: [
                    CommunitySubtabPager(
                      labels: const ['모임 찾기', '내 모임'],
                      keys: const ['match-find-posts', 'match-my-posts'],
                      active: !_showMates,
                      onChanged: (value) => setState(() => _showMine = value),
                      children: [
                        ListView(
                          key: const PageStorageKey('find-groups-list'),
                          primary: true,
                          padding: EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            100 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            _sectionHeading(
                              '운동 종목',
                              '함께 운동하고 싶은 종목을 선택해보세요.',
                              action: TextButton(
                                key: const Key('match-all-sports'),
                                style: TextButton.styleFrom(
                                  disabledBackgroundColor: scheme.primary,
                                  disabledForegroundColor: scheme.onPrimary,
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _sport == null
                                    ? null
                                    : () => _chooseSport(null),
                                child: const Text(
                                  '전체 종목',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            SportPhotoStrip(
                              sports: RecruitmentMatcher.sports,
                              selected: _sport,
                              keyPrefix: 'community-sport',
                              compact: true,
                              onSelected: (sport) =>
                                  _chooseSport(_sport == sport ? null : sport),
                            ),
                            const SizedBox(height: 4),
                            _dateSection(now, days, scheme),
                            const SizedBox(height: 6),
                            _filterPanel(
                              options: options,
                              app: app,
                              filter: filter,
                              scheme: scheme,
                            ),
                            const SizedBox(height: 22),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        filter.active ? '조건에 맞는 모임' : '추천 모임',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -0.4,
                                            ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        filter.active
                                            ? '선택한 조건을 기준으로 모았어요.'
                                            : '내 운동 프로필과 가까운 모임을 추천해요.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${results.length}개',
                                    style: TextStyle(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (results.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 26,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.search_off_rounded,
                                      size: 34,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 9),
                                    Text(
                                      '조건에 맞는 모집글이 없어요.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '종목이나 날짜, 상세 조건을 바꿔 다시 찾아보세요.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            for (final result in results) ...[
                              if (result.reasons.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    8,
                                    8,
                                    8,
                                    4,
                                  ),
                                  child: Text(
                                    result.reasons.take(3).join(' · '),
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              RecruitmentCard(post: result.post),
                            ],
                          ],
                        ),
                        ListView(
                          key: const PageStorageKey('my-groups-list'),
                          primary: true,
                          padding: EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            100 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: _myGroups(app, now),
                        ),
                      ],
                    ),
                    MateMatchingScreen(embedded: true, active: _showMates),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
