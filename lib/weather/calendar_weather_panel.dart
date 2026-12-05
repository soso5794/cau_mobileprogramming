import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'calendar_weather_controller.dart';
import 'weather_condition.dart';
import 'weather_forecast.dart';
import 'weather_region_search_field.dart';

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
          controller.locating
              ? '현재 위치를 확인하는 중…'
              : '날씨 기준 지역 · ${controller.place?.name ?? '현재 위치 미확인'}',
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
              label: const Text('현재 위치 사용'),
            ),
            TextButton.icon(
              key: const Key('calendar-weather-refresh'),
              onPressed: controller.loading || controller.place == null
                  ? null
                  : controller.refresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('새로고침'),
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
                label: Text(sport == '런닝' ? '러닝' : sport),
                selected: sport == controller.sport,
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
                Text(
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
        const Text('최근 92일까지만 조회할 수 있어요'),
        const Text('저장한 운동 일정은 아래에서 확인할 수 있어요.'),
      ];
    }
    if (controller.loading) {
      return [
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
        Text(controller.locating ? '현재 위치를 확인하는 중…' : '선택한 지역의 날씨를 불러오는 중…'),
        const Text('날씨를 불러오는 중에도 일정은 확인·추가할 수 있어요.'),
      ];
    }
    if (controller.error != null) {
      return [
        Text(controller.error!),
        const SizedBox(height: 8),
        const Text('운동 일정은 계속 사용할 수 있어요. 위 검색창에서 지역을 검색해도 돼요.'),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const Key('calendar-weather-retry'),
            onPressed: controller.refresh,
            child: const Text('다시 시도'),
          ),
        ),
      ];
    }
    if (controller.forecast == null) {
      return [const Text('현재 위치를 확인하거나 지역을 검색하면 달력에 날씨가 표시돼요.')];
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
      Text('기준 지역 · ${controller.place!.name}'),
      Text(
        '선택 지역의 ${past ? '과거 자료' : '예보'}이며 일정 장소와 다를 수 있어요.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      Text(
        '${date.month}/${date.day} ${controller.hour.toString().padLeft(2, '0')}:00 ${past ? '과거 날씨 · 보관된 예보 자료' : '예보'} · KST',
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
              semanticLabel: weatherCondition(sample.code).label,
            ),
            Text(
              '${sample.temperature.toStringAsFixed(1)}°C · ${weatherCondition(sample.code).label}',
              key: const Key('calendar-weather-temperature'),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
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
              '${controller.sport == '런닝' ? '러닝' : controller.sport} 운동 환경 ${evaluation.score}점 · ${ScoreColors.label(evaluation.score)}',
              key: const Key('calendar-weather-score'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            );
          },
        ),
        Text(
          '강수확률 ${sample.rainProbability?.round() ?? '-'}% · 바람 ${sample.wind.toStringAsFixed(1)}m/s',
        ),
        if ((sample.rainProbability ?? 0) >= 50)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('비 예보가 있어요. 다른 시간도 비교해보세요.'),
          ),
      ] else ...[
        Text(
          futureOutOfRange ? '아직 예보가 없어요' : '이 시간의 날씨 자료가 없어요',
          key: const Key('calendar-weather-unavailable'),
        ),
        Text(
          futureOutOfRange
              ? '예보는 최대 7일 범위에서 제공해요. 일정은 미리 추가할 수 있어요.'
              : hours.isNotEmpty
              ? '제공되는 다른 시간을 아래에서 선택해주세요.'
              : '이 날짜에는 제공된 시간별 자료가 없어요. 다른 날짜를 확인해주세요.',
        ),
      ],
      if (hours.isNotEmpty)
        ExpansionTile(
          key: const PageStorageKey('calendar-weather-details'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('시간별 날씨와 지수 근거'),
          children: [
            if (sample != null) ...[
              Text(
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
                    child: Text(reason),
                  ),
                ),
            ],
            const Text('날짜 칸은 항상 18시 날씨이며 아래 선택은 상세 시간만 바꿔요.'),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final hour in hours)
                    Builder(
                      builder: (context) {
                        final kstHour = hour.time
                            .toUtc()
                            .add(const Duration(hours: 9))
                            .hour;
                        return ChoiceChip(
                          key: ValueKey('calendar-weather-hour-$kstHour'),
                          avatar: Icon(
                            weatherCondition(hour.code).icon,
                            size: 18,
                          ),
                          label: Text(
                            '${kstHour.toString().padLeft(2, '0')}:00\n${hour.temperature.toStringAsFixed(1)}°C',
                          ),
                          selected: kstHour == controller.hour,
                          onSelected: (_) => controller.selectHour(kstHour),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      if (DateUtils.isSameDay(date, controller.today)) ...[
        const Divider(),
        Text(
          '오늘의 현재 날씨 · ${koreanWeatherTime(data.current.time)} KST',
          key: const Key('calendar-weather-current'),
        ),
        Text(
          '${data.current.temperature.toStringAsFixed(1)}°C · ${weatherCondition(data.current.code).label}',
        ),
      ],
      const SizedBox(height: 8),
      Text(
        '조회 ${koreanWeatherTime(data.fetchedAt)} KST',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 4),
      Text(
        '출처: Open-Meteo · CC BY 4.0 · https://open-meteo.com/\n지역 좌표: 기상청 (2026.10). 현재 위치 사용 시 기기 좌표가 Open-Meteo로 전송돼요.\n현재 날씨도 모델 추정값이며 운동지수는 참고용 규칙이에요. 미세먼지·코트 점유·바닥 상태는 반영하지 않아요.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}
