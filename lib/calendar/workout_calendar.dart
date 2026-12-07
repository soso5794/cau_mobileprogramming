import 'package:exercise_assist/l10n/app_localizations.dart';
import '../league/league_screens.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../members/member_widgets.dart';
import '../theme/app_theme.dart';
import '../design/photo_cards.dart';
import '../routing/app_routes.dart';
import 'event_editor.dart';
import 'workout_event.dart';
import '../weather/calendar_weather_controller.dart';
import '../weather/calendar_weather_panel.dart';
import '../weather/weather_condition.dart';
import '../weather/weather_forecast.dart';

class WorkoutCalendar extends StatefulWidget {
  const WorkoutCalendar({super.key, this.initialDate, this.active = true});
  final DateTime? initialDate;
  final bool active;
  @override
  State<WorkoutCalendar> createState() => _WorkoutCalendarState();
}

class _WorkoutCalendarState extends State<WorkoutCalendar>
    with WidgetsBindingObserver {
  late DateTime selected, month;
  CalendarWeatherController? _weather;
  bool _startedWeather = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = widget.initialDate ?? koreaNow();
    selected = DateTime(now.year, now.month, now.day);
    month = DateTime(now.year, now.month);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.read<AppState>();
    _weather ??= CalendarWeatherController(
      loadForecast: (place, {required refresh}) =>
          app.calendarForecastForPlace(place, refresh: refresh),
      locationService: app.locationService,
      sport:
          app.selectedSports
              .where(ExerciseConditions.sports.contains)
              .firstOrNull ??
          '런닝',
    );
    _startWeather();
  }

  void _startWeather() {
    if (!widget.active || _startedWeather) return;
    _startedWeather = true;
    _weather!.useCurrentLocation();
  }

  @override
  void didUpdateWidget(WorkoutCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _startWeather();
      _weather!.refreshIfStale();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.active) {
      _weather?.refreshIfStale();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _weather?.dispose();
    super.dispose();
  }

  void shift(int by) => setState(() {
    month = DateTime(month.year, month.month + by);
    selected = month;
  });
  Future<void> edit([WorkoutEvent? event]) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => EventEditor(date: selected, event: event),
  );
  Future<void> remove(WorkoutEvent e) async {
    final vm = context.read<AppState>().members;
    final owner = vm.profile!.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const AppText('일정을 삭제할까요?'),
        content: AppText(e.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const AppText('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const AppText('삭제'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await vm.deleteEvent(e.id, ownerId: owner);
    }
  }

  String clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _weather!,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final app = context.watch<AppState>();
    final vm = app.members;
    final allEvents = app.calendarEvents;
    final p = vm.profile;
    if (p == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final weather = _weather!;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final offset = month.weekday % 7;
    final cells = ((count + offset) / 7).ceil() * 7;
    final events = allEvents.where((e) => e.occursOn(selected)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final monthStart = DateTime(month.year, month.month);
    final nextMonth = DateTime(month.year, month.month + 1);
    final monthEvents = allEvents
        .where((e) => e.start.isBefore(nextMonth) && e.end.isAfter(monthStart))
        .toList();
    final monthCompleted = monthEvents.where((e) => e.completed).length;
    final monthRemaining = monthEvents.length - monthCompleted;
    final heroSport = app.selectedSports.firstOrNull ?? '런닝';

    Widget monthStat(IconData icon, String value, String label) => Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 94),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant.withAlpha(150)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: scheme.primary, size: 20),
            const SizedBox(height: 6),
            AppText(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            AppText(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            '내 운동 캘린더',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          AppText(
            '${month.year}년 ${month.month}월  ·  $monthRemaining개 남음  ·  $monthCompleted개 완료',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              monthStat(
                Icons.event_available_rounded,
                '$monthRemaining',
                '이번 달 남은 일정',
              ),
              const SizedBox(width: 8),
              monthStat(Icons.check_circle_rounded, '$monthCompleted', '운동 완료'),
              const SizedBox(width: 8),
              monthStat(
                Icons.sports_rounded,
                '${monthEvents.map((e) => e.sport).toSet().length}',
                '활동 종목',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => openLeague(context, kind: 'meetings'),
                icon: const Icon(Icons.handshake_outlined, size: 17),
                label: const AppText('운동 약속'),
              ),
              OutlinedButton.icon(
                onPressed: () => openLeague(context, kind: 'activity'),
                icon: const Icon(Icons.history_rounded, size: 17),
                label: const AppText('내 운동 이력'),
              ),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant.withAlpha(120)),
            ),
            child: Row(
              children: [
                IconButton(
                  key: const Key('calendar-prev'),
                  tooltip: context.tr('이전 달'),
                  onPressed: month.isAfter(DateTime(2000))
                      ? () => shift(-1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: AppText(
                    '${month.year}년 ${month.month}월',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('calendar-next'),
                  tooltip: context.tr('다음 달'),
                  onPressed: month.isBefore(DateTime(2100, 12))
                      ? () => shift(1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          if (weather.place != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AppText(
                '${weather.place!.name} · 날짜 칸은 18시 날씨 (KST)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          // Full-width calendar with short elliptical date cells.
          LayoutBuilder(
            builder: (context, constraints) {
              final gridWidth = constraints.maxWidth;
              final cellWidth = (gridWidth - 6 * 2) / 7;
              final cellHeight = (cellWidth * 0.78)
                  .clamp(32.0, 44.0)
                  .toDouble();
              return Center(
                child: SizedBox(
                  key: const Key('calendar-compact-grid'),
                  width: gridWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 2),
                        child: Row(
                          children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(
                                child: Center(
                                  child: AppText(
                                    ['일', '월', '화', '수', '목', '금', '토'][i],
                                    style: TextStyle(
                                      color: i == 0
                                          ? scheme.tertiary
                                          : i == 6
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      GridView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cells,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisExtent: cellHeight,
                          crossAxisSpacing: 2,
                          mainAxisSpacing: 2,
                        ),
                        itemBuilder: (c, i) {
                          final day = i - offset + 1;
                          if (day < 1 || day > count)
                            return const SizedBox.shrink();
                          final date = DateTime(month.year, month.month, day);
                          final active = date == selected;
                          final hasEvents = allEvents.any(
                            (e) => e.occursOn(date),
                          );
                          final today = DateUtils.isSameDay(
                            date,
                            weather.today,
                          );
                          final sample = weather.sample(
                            date,
                            atHour: CalendarWeatherController.calendarHour,
                          );
                          return Semantics(
                            label: context.tr(
                              '${month.month}월 $day일${hasEvents ? ', 일정 있음' : ''}${sample == null ? '' : ', 18시 ${weather.isPast(date) ? '과거 날씨' : '예보'} ${weatherCondition(sample.code).label}, ${sample.temperature.toStringAsFixed(1)}도'}',
                            ),
                            selected: active,
                            button: true,
                            child: InkWell(
                              key: ValueKey('calendar-day-$day'),
                              customBorder: const CircleBorder(
                                eccentricity: 1.0,
                              ),
                              onTap: () {
                                setState(() => selected = date);
                                weather.refreshIfStale();
                              },
                              child: ExcludeSemantics(
                                child: Container(
                                  key: ValueKey('calendar-day-shape-$day'),
                                  padding: const EdgeInsets.all(2),
                                  decoration: ShapeDecoration(
                                    color: today
                                        ? AppTheme.selectionLime
                                        : active
                                        ? scheme.primary
                                        : scheme.surfaceContainerLow,
                                    shape: CircleBorder(
                                      eccentricity: 1.0,
                                      side: BorderSide(
                                        color: today || active
                                            ? scheme.primary
                                            : scheme.outlineVariant.withAlpha(
                                                75,
                                              ),
                                        width: today ? 1.5 : 0.7,
                                      ),
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AppText(
                                              '$day',
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: active && !today
                                                    ? scheme.onPrimary
                                                    : scheme.onSurface,
                                                fontWeight: active || today
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                fontSize: 14,
                                              ),
                                            ),
                                            if (hasEvents) ...[
                                              const SizedBox(width: 3),
                                              Icon(
                                                Icons.circle,
                                                size: 4,
                                                color: active && !today
                                                    ? scheme.onPrimary
                                                    : scheme.primary,
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (sample != null)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                weatherCondition(
                                                  sample.code,
                                                ).icon,
                                                key: ValueKey(
                                                  'calendar-weather-icon-$day',
                                                ),
                                                size: 12,
                                                color: active && !today
                                                    ? scheme.onPrimary
                                                    : scheme.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                context.tr(
                                                  '${sample.temperature.round()}°',
                                                ),
                                                key: ValueKey(
                                                  'calendar-weather-temp-$day',
                                                ),
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: active && !today
                                                      ? scheme.onPrimary
                                                      : scheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 5, 2, 6),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: scheme.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: AppText(
                        '운동 일정',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 10,
                      decoration: ShapeDecoration(
                        color: AppTheme.selectionLime,
                        shape: CircleBorder(
                          eccentricity: 1.0,
                          side: BorderSide(color: scheme.primary, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: AppText(
                        '오늘',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                AppText(
                  '날씨는 예보 자료가 있는 날짜에 표시돼요.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppText(
                '${selected.month}월 ${selected.day}일 · '
                '${['월', '화', '수', '목', '금', '토', '일'][selected.weekday - 1]}요일',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                onPressed: () => setState(() {
                  final n = weather.today;
                  selected = DateTime(n.year, n.month, n.day);
                  month = DateTime(n.year, n.month);
                }),
                icon: const Icon(Icons.today_rounded, size: 16),
                label: const AppText('오늘로 이동'),
              ),
            ],
          ),
          _CalendarScheduleDisclosure(
            eventCount: events.length,
            children: [
              if (events.isEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: scheme.outlineVariant.withAlpha(150),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 62,
                          height: 62,
                          child: SportPhoto(sport: heroSport),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              '아직 등록된 일정이 없어요',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 3),
                            AppText(
                              '운동 계획을 추가하고 꾸준한 기록을 만들어보세요.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              for (final e in events)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 62,
                                height: 62,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    SportPhoto(sport: e.sport),
                                    const PhotoShade(strength: 0.28),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppText(
                                    e.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  AppText(
                                    '${clock(e.start)} · ${e.minutes}분 · ${e.sport}${e.place.isEmpty ? '' : ' · ${e.place}'}',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (e.isRecruitment)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: AppText(
                                        '모집 연동 일정',
                                        style: TextStyle(
                                          color: scheme.primary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (e.notes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: AppText(
                              e.id.startsWith('weather-plan-') &&
                                      e.notes.startsWith('실제 7일 예보 · ')
                                  ? e.notes.replaceFirst(
                                      '실제 7일 예보',
                                      '실제 일주일간 예보',
                                    )
                                  : e.notes,
                            ),
                          ),
                        if (allEvents.any(e.overlaps))
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: AppText(
                              '같은 시간에 겹치는 일정이 있어요. 참가할 모임을 확인해주세요.',
                              style: TextStyle(color: scheme.error),
                            ),
                          ),
                        if (!DateUtils.isSameDay(
                          e.start,
                          e.end.subtract(const Duration(microseconds: 1)),
                        ))
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: AppText(
                              '${e.start.month}/${e.start.day} ${clock(e.start)} ~ ${e.end.month}/${e.end.day} ${clock(e.end)}',
                            ),
                          ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilterChip(
                              label: AppText(e.completed ? '운동 완료' : '예정'),
                              selected: e.completed,
                              onSelected:
                                  vm.busy ||
                                      app.league.busy ||
                                      e.id.startsWith('running-') ||
                                      e.id.startsWith('league-g-')
                                  ? null
                                  : (v) => e.id.startsWith('league-')
                                        ? app.league.complete(e.id, v)
                                        : vm.saveEvent(
                                            e.withCompleted(v),
                                            ownerId: p.id,
                                          ),
                            ),
                            if (e.recruitmentId != null)
                              TextButton.icon(
                                key: Key('calendar-post-${e.recruitmentId}'),
                                onPressed: () => context.push(
                                  '/community/posts/${Uri.encodeComponent(e.recruitmentId!)}',
                                ),
                                icon: const Icon(Icons.groups_outlined),
                                label: const AppText('모집 상세'),
                              ),
                            if (e.id.startsWith('running-'))
                              TextButton(
                                onPressed: () => context.push(
                                  '/me/running-records/${Uri.encodeComponent(e.id.substring(8))}',
                                ),
                                child: const AppText('러닝 상세'),
                              ),
                            if (e.id.startsWith('league-'))
                              TextButton(
                                onPressed: () => openLinkedEvent(context, e.id),
                                child: const AppText('연결 상세'),
                              ),
                            if (!e.isRecruitment &&
                                !e.id.startsWith('league-') &&
                                !e.id.startsWith('running-'))
                              IconButton(
                                tooltip: context.tr('일정 수정'),
                                onPressed: vm.busy ? null : () => edit(e),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                            if (!e.isRecruitment &&
                                !e.id.startsWith('league-') &&
                                !e.id.startsWith('running-'))
                              IconButton(
                                tooltip: context.tr('일정 삭제'),
                                onPressed: vm.busy ? null : () => remove(e),
                                icon: const Icon(Icons.delete_outline),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('calendar-add'),
                onPressed: vm.busy ? null : () => edit(),
                icon: const Icon(Icons.add_rounded),
                label: const AppText('운동 일정 추가'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.planPage),
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                key: const Key('calendar-ai-weekly-plan'),
                label: const AppText('AI 주간 운동 계획 만들기'),
              ),
            ],
          ),
          if (vm.error != null) MemberError(vm),
          const SizedBox(height: 12),
          CalendarWeatherDisclosure(controller: weather, date: selected),
        ],
      ),
    );
  }
}

/// Keep the selected day's events and planning action in one inline section.
class _CalendarScheduleDisclosure extends StatelessWidget {
  const _CalendarScheduleDisclosure({
    required this.eventCount,
    required this.children,
  });

  final int eventCount;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('calendar-schedule-summary'),
      margin: EdgeInsets.zero,
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ExpansionTile(
        key: const PageStorageKey('calendar-schedule-toggle'),
        initiallyExpanded: false,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        leading: const Icon(Icons.event_note_outlined, size: 28),
        title: Text(
          context.tr('운동 일정 · $eventCount개'),
          key: const Key('calendar-schedule-toggle-label'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const Divider(), ...children],
      ),
    );
  }
}
