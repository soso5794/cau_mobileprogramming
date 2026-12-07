import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../routing/app_routes.dart';
import '../models/sport_icons.dart';
import '../weather/weather_forecast.dart';
import '../weather/weather_service.dart';
import '../theme/app_theme.dart';

/// 실시간 예보를 지도/주간 계획과 같은 AppState 캐시에서 읽는다.
/// 임의 날씨·수동 슬라이더는 제거하고, 조회 실패는 '조회 불가'로 표시한다.
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  int _selectedDay = 0; // 오늘부터 7일
  Future<WeatherForecast>? _forecast;
  String? _forecastKey;

  void _ensureForecast(AppState app, String location, {bool refresh = false}) {
    if (!refresh && _forecastKey == location && _forecast != null) return;
    _forecastKey = location;
    _forecast = app.forecastForLocation(location, refresh: refresh);
    _selectedDay = 0;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    String? sport = app.currentSport;
    String? location = app.currentLocation;
    if (sport == null || location == null) {
      for (final item in app.selectedSports) {
        final selectedPlace = app.plannerLocationOf(item);
        if (selectedPlace != null) {
          sport = item;
          location = selectedPlace;
          break;
        }
      }
    }
    final scheme = Theme.of(context).colorScheme;
    if (sport == null || location == null) {
      return _emptyState(context, app);
    }
    _ensureForecast(app, location);
    final selectedSport = sport;
    final selectedLocation = location;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (app.selectedSports.length > 1)
          Wrap(
            spacing: 8,
            children: [
              for (final item in sportsInDisplayOrder(app.selectedSports))
                ChoiceChip(
                  key: Key('analysis-sport-$item'),
                  avatar: Icon(
                    sportIcon(item),
                    size: 16,
                    color: item == selectedSport
                        ? sportSelectionForeground(sportColor(item))
                        : sportColor(item),
                  ),
                  label: AppText(item),
                  selected: item == selectedSport,
                  selectedColor: sportSelectionColor(item),
                  labelStyle:
                      item == selectedSport && sportSelectionColor(item) != null
                      ? TextStyle(
                          color: sportSelectionForeground(
                            sportSelectionColor(item)!,
                          ),
                        )
                      : null,
                  checkmarkColor: sportSelectionColor(item) == null
                      ? null
                      : sportSelectionForeground(sportSelectionColor(item)!),
                  onSelected: (_) {
                    final locations = app.locationsOf(item);
                    if (locations.isNotEmpty) {
                      app.selectTarget(item, locations.first);
                    } else {
                      context.push(AppRoutes.locationsPath(item));
                    }
                  },
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('analysis-location'),
                initialValue: selectedLocation,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('운동 장소')),
                items: [
                  for (final place in app.locationsOf(selectedSport))
                    DropdownMenuItem(
                      value: place,
                      child: AppText(place, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) app.selectTarget(selectedSport, value);
                },
              ),
            ),
            IconButton(
              key: const Key('analysis-refresh'),
              tooltip: context.tr('예보 새로고침'),
              onPressed: () => setState(
                () => _ensureForecast(app, selectedLocation, refresh: true),
              ),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              key: const Key('analysis-manage-locations'),
              tooltip: context.tr('장소 관리'),
              onPressed: () =>
                  context.push(AppRoutes.locationsPath(selectedSport)),
              icon: const Icon(Icons.edit_location_alt_outlined),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                  icon: Icons.cloud_outlined,
                  text: '실시간 예보 기반 운동 분석',
                ),
                const SizedBox(height: 6),
                AppText(
                  '같은 장소·시간·종목에는 지도와 주간 계획에서 동일한 예보와 산정 규칙을 사용합니다.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                FutureBuilder<WeatherForecast>(
                  future: _forecast,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snapshot.hasError || !snapshot.hasData) {
                      final message = snapshot.error is WeatherFailure
                          ? (snapshot.error! as WeatherFailure).message
                          : '날씨를 조회하지 못했어요. 장소 좌표와 인터넷 연결을 확인해주세요.';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 36),
                          const SizedBox(height: 8),
                          AppText(message, textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => setState(
                              () => _ensureForecast(
                                app,
                                selectedLocation,
                                refresh: true,
                              ),
                            ),
                            icon: const Icon(Icons.refresh),
                            label: const AppText('다시 조회'),
                          ),
                        ],
                      );
                    }
                    return _forecastContent(
                      app,
                      snapshot.data!,
                      selectedSport,
                      selectedLocation,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const AppText('출처: Open-Meteo · CC BY 4.0 · 시간은 한국 표준시(KST) 기준입니다.'),
        const SizedBox(height: 4),
        AppText(
          '운동 환경지수는 기온·습도·바람·강수 조건을 이용한 앱 내부 참고 점수이며, 미세먼지·시설 운영·코트 상태를 보장하지 않습니다.',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context, AppState app) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insights_outlined,
              size: 64,
              color: scheme.outlineVariant,
            ),
            const SizedBox(height: 12),
            const AppText('운동과 실제 좌표가 있는 장소를 등록해주세요.'),
            const SizedBox(height: 12),
            if (app.selectedSports.isEmpty)
              FilledButton.icon(
                onPressed: () => context.push(AppRoutes.editProfile),
                icon: const Icon(Icons.add),
                label: const AppText('운동 추가'),
              )
            else
              Wrap(
                spacing: 8,
                children: [
                  for (final s in sportsInDisplayOrder(app.selectedSports))
                    OutlinedButton(
                      onPressed: () => context.push(AppRoutes.locationsPath(s)),
                      child: AppText('$s 장소 등록'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _forecastContent(
    AppState app,
    WeatherForecast forecast,
    String sport,
    String location,
  ) {
    final now = koreaNow();
    final selectedDate = DateTime(now.year, now.month, now.day + _selectedDay);
    final sample = app.weatherAtKst(
      forecast,
      selectedDate,
      hour: app.weatherEvaluationHour,
    );
    final scores = List<int?>.generate(7, (offset) {
      final day = DateTime(now.year, now.month, now.day + offset);
      return app.exerciseScoreAtKst(
        sport,
        forecast,
        day,
        hour: app.weatherEvaluationHour,
      );
    });
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          '${forecast.place.name} · ${koreanWeatherTime(forecast.fetchedAt)} 조회',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        const AppText('날짜 선택'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < 7; i++)
              ChoiceChip(
                key: Key('analysis-day-$i'),
                label: AppText(
                  _dayLabel(DateTime(now.year, now.month, now.day + i)),
                ),
                selected: _selectedDay == i,
                onSelected: (_) => setState(() => _selectedDay = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const AppText('운동 예정 시간 (KST)'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: [
            for (final hour in [9, 12, 15, 18, 21])
              ChoiceChip(
                label: AppText('${hour.toString().padLeft(2, '0')}:00'),
                selected: app.weatherEvaluationHour == hour,
                onSelected: (_) => app.selectWeatherEvaluationHour(hour),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(
                  children: [
                    AppText(
                      i == 0
                          ? '오늘'
                          : _weekday(
                              DateTime(now.year, now.month, now.day + i),
                            ),
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scores[i] == null
                            ? scheme.surfaceContainerHighest
                            : ScoreColors.of(scores[i]!).withAlpha(35),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scores[i] == null
                              ? scheme.outlineVariant
                              : ScoreColors.of(scores[i]!),
                        ),
                      ),
                      child: AppText(
                        scores[i]?.toString() ?? '—',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: scores[i] == null
                              ? scheme.onSurfaceVariant
                              : ScoreColors.of(scores[i]!),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (sample == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: AppText(
                '선택한 날짜·시간은 예보 조회 범위 밖이거나 데이터가 없습니다. 점수를 생성하지 않았습니다.',
              ),
            ),
          )
        else ...[
          Builder(
            builder: (context) {
              final evaluation = ExerciseConditions.evaluate(sport, sample);
              final color = ScoreColors.of(evaluation.score);
              return Card(
                color: color.withAlpha(20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        '$sport · ${koreanWeatherTime(sample.time)} KST',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      AppText(
                        '${evaluation.score} / 100',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _metric(
                            '기온',
                            '${sample.temperature.toStringAsFixed(1)}°C',
                          ),
                          _metric('습도', '${sample.humidity.round()}%'),
                          _metric('바람', '${sample.wind.toStringAsFixed(1)}m/s'),
                          _metric(
                            '강수',
                            '${sample.precipitation.toStringAsFixed(1)}mm',
                          ),
                          _metric(
                            '강수확률',
                            '${sample.rainProbability?.round() ?? 0}%',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const AppText(
                        '점수 산정 근거',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      for (final reason in evaluation.reasons)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: AppText(
                            '• $reason',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        AppText(
          '예보 기준 시각: ${koreanWeatherTime(forecast.fetchedAt)} KST · 동일 장소의 주간 계획에서도 이 예보와 같은 점수 함수를 사용합니다.',
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _metric(String label, String value) => Chip(
    label: AppText('$label $value'),
    visualDensity: VisualDensity.compact,
  );
  String _dayLabel(DateTime date) =>
      '${date.month}/${date.day} ${_weekday(date)}';
  String _weekday(DateTime date) =>
      const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1];
}
