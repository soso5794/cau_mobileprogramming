import '../league/league_screens.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../members/member_widgets.dart';
import '../theme/app_theme.dart';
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
        title: const Text('일정을 삭제할까요?'),
        content: Text(e.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('삭제'),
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
    final scale = MediaQuery.textScalerOf(context);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final offset = month.weekday % 7;
    final cells = ((count + offset) / 7).ceil() * 7;
    final events = allEvents.where((e) => e.occursOn(selected)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '내 운동 캘린더',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(
            vm.sharedMode
                ? (p.isDemo
                      ? '개인·모집 일정 · DEMO 서버 작업 공간'
                      : '개인·모집 일정 · 공용 서버에 저장')
                : '개인·모집 일정 · 이 기기에 저장',
          ),
          const Text(
            '대회·약속·러닝 연결 기록은 이 기기에 저장됩니다.',
            style: TextStyle(fontSize: 12),
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: () => openLeague(context, kind: 'meetings'),
                child: const Text('운동 약속'),
              ),
              TextButton(
                onPressed: () => openLeague(context, kind: 'activity'),
                child: const Text('내 운동 이력'),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                key: const Key('calendar-prev'),
                tooltip: '이전 달',
                onPressed: month.isAfter(DateTime(2000))
                    ? () => shift(-1)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${month.year}년 ${month.month}월',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                key: const Key('calendar-next'),
                tooltip: '다음 달',
                onPressed: month.isBefore(DateTime(2100, 12))
                    ? () => shift(1)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (weather.place != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '${weather.place!.name} · 날짜 칸은 18시 날씨 (KST)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Row(
            children: [
              for (final d in ['일', '월', '화', '수', '목', '금', '토'])
                Expanded(child: Center(child: Text(d))),
            ],
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent:
                  84 +
                  (scale.scale(14) - 14).clamp(0, 100) * 1.5 +
                  (scale.scale(12) - 12).clamp(0, 100) * 1.5,
            ),
            itemBuilder: (c, i) {
              final day = i - offset + 1;
              if (day < 1 || day > count) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, day);
              final active = date == selected;
              final hasEvents = allEvents.any((e) => e.occursOn(date));
              final today = DateUtils.isSameDay(date, weather.today);
              final sample = weather.sample(
                date,
                atHour: CalendarWeatherController.calendarHour,
              );
              return Semantics(
                label:
                    '${month.month}월 $day일${hasEvents ? ', 일정 있음' : ''}${sample == null ? '' : ', 18시 ${weather.isPast(date) ? '과거 날씨' : '예보'} ${weatherCondition(sample.code).label}, ${sample.temperature.toStringAsFixed(1)}도'}',
                selected: active,
                button: true,
                child: InkWell(
                  key: ValueKey('calendar-day-$day'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() => selected = date);
                    weather.refreshIfStale();
                  },
                  child: ExcludeSemantics(
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: active ? scheme.primary : null,
                        borderRadius: BorderRadius.circular(12),
                        border: today
                            ? Border.all(color: scheme.primary)
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$day',
                              maxLines: 1,
                              style: TextStyle(
                                color: active ? scheme.onPrimary : null,
                              ),
                            ),
                          ),
                          if (sample != null) ...[
                            Icon(
                              weatherCondition(sample.code).icon,
                              key: ValueKey('calendar-weather-icon-$day'),
                              size: 18,
                              color: active
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${sample.temperature.round()}°',
                                key: ValueKey('calendar-weather-temp-$day'),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: active
                                      ? scheme.onPrimary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                          if (hasEvents)
                            Icon(
                              Icons.circle,
                              size: 5,
                              color: active ? scheme.onPrimary : scheme.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '● 운동 일정 · 자료가 있는 날짜만 날씨를 표시해요.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          CalendarWeatherPanel(controller: weather, date: selected),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${selected.month}월 ${selected.day}일 · ${events.length}개 일정',
              ),
              TextButton(
                onPressed: () => setState(() {
                  final n = weather.today;
                  selected = DateTime(n.year, n.month, n.day);
                  month = DateTime(n.year, n.month);
                }),
                child: const Text('오늘'),
              ),
            ],
          ),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('이 날짜에는 운동 일정이 없어요.'),
            ),
          for (final e in events)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      e.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${clock(e.start)} · ${e.minutes}분 · ${e.sport}${e.place.isEmpty ? '' : ' · ${e.place}'}',
                    ),
                    if (e.isRecruitment)
                      const Text(
                        '모집 연동 일정',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    if (e.notes.isNotEmpty) Text(e.notes),
                    if (allEvents.any(e.overlaps))
                      Text(
                        '같은 시간에 겹치는 일정이 있어요. 참가할 모임을 확인해주세요.',
                        style: TextStyle(color: scheme.error),
                      ),
                    if (!DateUtils.isSameDay(
                      e.start,
                      e.end.subtract(const Duration(microseconds: 1)),
                    ))
                      Text(
                        '${e.start.month}/${e.start.day} ${clock(e.start)} ~ ${e.end.month}/${e.end.day} ${clock(e.end)}',
                      ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          label: Text(e.completed ? '운동 완료' : '예정'),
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
                            label: const Text('모집 상세'),
                          ),
                        if (e.id.startsWith('running-'))
                          TextButton(
                            onPressed: () => context.push(
                              '/me/running-records/${Uri.encodeComponent(e.id.substring(8))}',
                            ),
                            child: const Text('러닝 상세'),
                          ),
                        if (e.id.startsWith('league-'))
                          TextButton(
                            onPressed: () => openLinkedEvent(context, e.id),
                            child: const Text('연결 상세'),
                          ),
                        if (!e.isRecruitment &&
                            !e.id.startsWith('league-') &&
                            !e.id.startsWith('running-'))
                          IconButton(
                            tooltip: '일정 수정',
                            onPressed: vm.busy ? null : () => edit(e),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        if (!e.isRecruitment &&
                            !e.id.startsWith('league-') &&
                            !e.id.startsWith('running-'))
                          IconButton(
                            tooltip: '일정 삭제',
                            onPressed: vm.busy ? null : () => remove(e),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          FilledButton.icon(
            key: const Key('calendar-add'),
            onPressed: vm.busy ? null : () => edit(),
            icon: const Icon(Icons.add),
            label: const Text('운동 일정 추가'),
          ),
          if (vm.error != null) MemberError(vm),
        ],
      ),
    );
  }
}
