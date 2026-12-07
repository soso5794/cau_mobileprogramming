import 'package:exercise_assist/l10n/app_localizations.dart';
import '../models/sport_icons.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'calendar_weather_controller.dart';
import 'weather_condition.dart';
import 'weather_forecast.dart';
import 'weather_region_search_field.dart';

/// Compact calendar summary; expands in place without navigating or fetching.
class CalendarWeatherDisclosure extends StatelessWidget {
  const CalendarWeatherDisclosure({
    super.key,
    required this.controller,
    required this.date,
  });

  final CalendarWeatherController controller;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sample = controller.sample(date);
    final condition = sample == null ? null : weatherCondition(sample.code);
    final time = '${controller.hour.toString().padLeft(2, '0')}:00';
    final summary = controller.isTooOld(date)
        ? '최근 92일까지만 조회할 수 있어요'
        : controller.loading
        ? '날씨를 불러오는 중…'
        : controller.error != null
        ? '날씨를 불러오지 못했어요 · 눌러서 확인'
        : sample == null
        ? '날씨 자료 없음 · 지역 및 시간 확인'
        : '${sample.temperature.toStringAsFixed(1)}°C · ${condition!.label}';
    return Card(
      key: const Key('calendar-weather-summary'),
      margin: EdgeInsets.zero,
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ExpansionTile(
        key: const PageStorageKey('calendar-weather-toggle'),
        initiallyExpanded: false,
        maintainState: true,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
        leading: Icon(condition?.icon ?? Icons.cloud_outlined, size: 28),
        title: Text(
          context.tr('날씨 · $summary'),
          key: const Key('calendar-weather-toggle-label'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: AppText(
          '${controller.place?.name ?? '지역 미선택'} · ${date.month}/${date.day} $time KST',
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          CalendarWeatherPanel(controller: controller, date: date),
        ],
      ),
    );
  }
}

class CalendarWeatherPanel extends StatelessWidget {
  const CalendarWeatherPanel({
    super.key,
    required this.controller,
    required this.date,
  });
  final CalendarWeatherController controller;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(
            controller.locating
                ? '현재 위치를 확인하는 중…'
                : '날씨 기준 지역 · ${controller.place?.name ?? '현재 위치 미확인'}',
          ),
          key: const Key('calendar-weather-place'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        WeatherRegionSearchField(
          key: const Key('calendar-weather-region-search'),
          onSelected: controller.selectPlace,
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            TextButton.icon(
              key: const Key('calendar-weather-gps'),
              onPressed: controller.locating
                  ? null
                  : controller.useCurrentLocation,
              icon: const Icon(Icons.my_location, size: 18),
              label: const AppText('현재 위치 사용'),
            ),
            TextButton.icon(
              key: const Key('calendar-weather-refresh'),
              onPressed: controller.loading || controller.place == null
                  ? null
                  : controller.refresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const AppText('새로고침'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final sport in ExerciseConditions.sports)
              ChoiceChip(
                key: ValueKey('calendar-weather-sport-$sport'),
                label: AppText(sport == '런닝' ? '러닝' : sport),
                selected: sport == controller.sport,
                selectedColor: sportSelectionColor(sport),
                labelStyle:
                    sport == controller.sport &&
                        sportSelectionColor(sport) != null
                    ? TextStyle(
                        color: sportSelectionForeground(
                          sportSelectionColor(sport)!,
                        ),
                      )
                    : null,
                checkmarkColor: sportSelectionColor(sport) == null
                    ? null
                    : sportSelectionForeground(sportSelectionColor(sport)!),
                onSelected: (_) => controller.selectSport(sport),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          key: const Key('calendar-weather-panel'),
          margin: EdgeInsets.zero,
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  '${date.month}월 ${date.day}일 운동 날씨',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ..._content(context),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  List<Widget> _content(BuildContext context) {
    if (controller.isTooOld(date)) {
      return [
        const AppText('최근 92일까지만 조회할 수 있어요'),
        const AppText('저장한 운동 일정은 캘린더에서 확인할 수 있어요.'),
      ];
    }
    if (controller.loading) {
      return [
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
        AppText(controller.locating ? '현재 위치를 확인하는 중…' : '선택한 지역의 날씨를 불러오는 중…'),
        const AppText('날씨를 불러오는 중에도 일정은 확인·추가할 수 있어요.'),
      ];
    }
    if (controller.error != null) {
      return [
        AppText(controller.error!),
        const SizedBox(height: 8),
        const AppText('운동 일정은 계속 사용할 수 있어요. 위 검색창에서 지역을 검색해도 돼요.'),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const Key('calendar-weather-retry'),
            onPressed: controller.refresh,
            child: const AppText('다시 시도'),
          ),
        ),
      ];
    }
    if (controller.forecast == null) {
      return [const AppText('현재 위치를 확인하거나 지역을 검색하면 달력에 날씨가 표시돼요.')];
    }
    final data = controller.forecast!;
    final sample = controller.sample(date);
    final hours = controller.hoursOn(date);
    final past = controller.isPast(date);
    final futureOutOfRange =
        !past &&
        !date.isBefore(
          DateTime(
            controller.today.year,
            controller.today.month,
            controller.today.day + 7,
          ),
        );
    final scheme = Theme.of(context).colorScheme;
    return [
      AppText('기준 지역 · ${controller.place!.name}'),
      AppText(
        '선택 지역의 ${past ? '과거 자료' : '예보'}이며 일정 장소와 다를 수 있어요.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      Text(
        context.tr(
          '${date.month}/${date.day} ${controller.hour.toString().padLeft(2, '0')}:00 ${past ? '과거 날씨 · 보관된 예보 자료' : '예보'} · KST',
        ),
        key: const Key('calendar-weather-time'),
      ),
      if (sample != null) ...[
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              weatherCondition(sample.code).icon,
              size: 32,
              semanticLabel: context.trOrNull(
                weatherCondition(sample.code).label,
              ),
            ),
            Text(
              context.tr(
                '${sample.temperature.toStringAsFixed(1)}°C · ${weatherCondition(sample.code).label}',
              ),
              key: const Key('calendar-weather-temperature'),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Builder(
          builder: (context) {
            final evaluation = ExerciseConditions.evaluate(
              controller.sport,
              sample,
            );
            return Text(
              context.tr(
                '${controller.sport == '런닝' ? '러닝' : controller.sport} 운동 환경 ${evaluation.score}점 · ${ScoreColors.label(evaluation.score)}',
              ),
              key: const Key('calendar-weather-score'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            );
          },
        ),
        AppText(
          '강수확률 ${sample.rainProbability?.round() ?? '-'}% · 바람 ${sample.wind.toStringAsFixed(1)}m/s',
        ),
        if ((sample.rainProbability ?? 0) >= 50)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: AppText('비 예보가 있어요. 다른 시간도 비교해보세요.'),
          ),
      ] else ...[
        Text(
          context.tr(futureOutOfRange ? '아직 예보가 없어요' : '이 시간의 날씨 자료가 없어요'),
          key: const Key('calendar-weather-unavailable'),
        ),
        AppText(
          futureOutOfRange
              ? '예보는 최대 7일 범위에서 제공해요. 일정은 미리 추가할 수 있어요.'
              : hours.isNotEmpty
              ? '제공되는 다른 시간을 아래에서 선택해주세요.'
              : '이 날짜에는 제공된 시간별 자료가 없어요. 다른 날짜를 확인해주세요.',
        ),
      ],
      if (hours.isNotEmpty) ...[
        const SizedBox(height: 16),
        AppText('시간별 날씨', style: Theme.of(context).textTheme.titleSmall),
        const AppText('좌우로 넘겨 시간을 선택하세요.'),
        const SizedBox(height: 8),
        _HourlyWeatherStrip(
          date: date,
          hours: hours,
          selectedHour: controller.hour,
          onSelected: controller.selectHour,
        ),
        const SizedBox(height: 4),
        const AppText('날짜 칸은 항상 18시 날씨이며 시간 선택은 상세 날씨만 바꿔요.'),
      ],
      if (sample != null)
        ExpansionTile(
          key: const PageStorageKey('calendar-weather-details'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const AppText('운동지수 근거와 상세 정보'),
          children: [
            AppText(
              '습도 ${sample.humidity.round()}% · 시간당 강수 ${sample.precipitation.toStringAsFixed(1)}mm',
            ),
            const SizedBox(height: 8),
            for (final reason in ExerciseConditions.evaluate(
              controller.sport,
              sample,
            ).reasons)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AppText(reason),
                ),
              ),
          ],
        ),
      if (DateUtils.isSameDay(date, controller.today)) ...[
        const Divider(),
        Text(
          context.tr('오늘의 현재 날씨 · ${koreanWeatherTime(data.current.time)} KST'),
          key: const Key('calendar-weather-current'),
        ),
        AppText(
          '${data.current.temperature.toStringAsFixed(1)}°C · ${weatherCondition(data.current.code).label}',
        ),
      ],
      const SizedBox(height: 8),
      AppText(
        '조회 ${koreanWeatherTime(data.fetchedAt)} KST',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 4),
      AppText(
        '출처: Open-Meteo · CC BY 4.0 · https://open-meteo.com/\n지역 좌표: 기상청 (2026.10). 현재 위치 사용 시 기기 좌표가 Open-Meteo로 전송돼요.\n현재 날씨도 모델 추정값이며 운동지수는 참고용 규칙이에요. 미세먼지·코트 점유·바닥 상태는 반영하지 않아요.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}

class _HourlyWeatherStrip extends StatefulWidget {
  const _HourlyWeatherStrip({
    required this.date,
    required this.hours,
    required this.selectedHour,
    required this.onSelected,
  });

  final DateTime date;
  final List<WeatherSample> hours;
  final int selectedHour;
  final ValueChanged<int> onSelected;

  @override
  State<_HourlyWeatherStrip> createState() => _HourlyWeatherStripState();
}

class _HourlyWeatherStripState extends State<_HourlyWeatherStrip> {
  // The selected hour is revealed on mount; do not share PageStorage
  // with the enclosing ExpansionTile, which stores a bool.
  final _scroll = ScrollController(keepScrollOffset: false);
  final _cards = <int, GlobalKey>{};
  bool _revealScheduled = false;

  int _kstHour(WeatherSample sample) =>
      sample.time.toUtc().add(const Duration(hours: 9)).hour;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reposition after viewport or text scale changes as well as initial layout.
    MediaQuery.of(context);
    _revealSelection();
  }

  @override
  void didUpdateWidget(covariant _HourlyWeatherStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(widget.date, oldWidget.date) ||
        widget.selectedHour != oldWidget.selectedHour ||
        !identical(widget.hours.first, oldWidget.hours.first) ||
        widget.hours.length != oldWidget.hours.length) {
      _revealSelection();
    }
  }

  void _revealSelection() {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      // Keep an unavailable selected hour unchanged; reveal its nearest option.
      final nearest = widget.hours.reduce(
        (a, b) =>
            (_kstHour(a) - widget.selectedHour).abs() <=
                (_kstHour(b) - widget.selectedHour).abs()
            ? a
            : b,
      );
      final target = _cards[_kstHour(nearest)]?.currentContext
          ?.findRenderObject();
      if (target != null) {
        // Only scroll this horizontal strip, leaving the calendar page in place.
        _scroll.position.ensureVisible(target, alignment: 0.5);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        key: const Key('calendar-weather-hours'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            for (final sample in widget.hours)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Builder(
                  builder: (context) {
                    final hour = _kstHour(sample);
                    final selected = hour == widget.selectedHour;
                    final condition = weatherCondition(sample.code);
                    final time = '${hour.toString().padLeft(2, '0')}:00';
                    final temperature =
                        '${sample.temperature.toStringAsFixed(1)}°C';
                    final rain = sample.rainProbability?.round();
                    final rainLabel = rain == null ? '강수확률 -' : '강수 $rain%';
                    final border = BorderRadius.circular(12);
                    return Semantics(
                      key: _cards.putIfAbsent(hour, () => GlobalKey()),
                      button: true,
                      selected: selected,
                      label: context.tr(
                        '$time, ${condition.label}, $temperature, '
                        '${rain == null ? '강수확률 정보 없음' : '강수확률 $rain%'}',
                      ),
                      excludeSemantics: true,
                      onTap: () => widget.onSelected(hour),
                      child: Material(
                        color: selected
                            ? AppTheme.selectionLime
                            : scheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: border,
                          side: BorderSide(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: InkWell(
                          key: ValueKey('calendar-weather-hour-$hour'),
                          borderRadius: border,
                          onTap: () => widget.onSelected(hour),
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 96),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppText(time, style: textTheme.labelLarge),
                                    const SizedBox(width: 4),
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: selected
                                          ? Icon(
                                              Icons.check_circle,
                                              size: 16,
                                              color: scheme.primary,
                                            )
                                          : null,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Icon(condition.icon, size: 28),
                                const SizedBox(height: 8),
                                AppText(
                                  temperature,
                                  style: textTheme.titleMedium,
                                ),
                                AppText(rainLabel, style: textTheme.bodySmall),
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
        ),
      ),
    );
  }
}
