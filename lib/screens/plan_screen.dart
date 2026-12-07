import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../features/ai_workout_planner.dart';
import '../models/sport_icons.dart';
import '../routing/app_routes.dart';
import '../theme/app_theme.dart';
import '../weather/weather_forecast.dart';

/// 분석 화면과 같은 AppState 예보 캐시/평가 함수를 사용한다.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  String? _key;
  Future<Map<String, List<int?>?>>? _scoresFuture;
  DateTime? _latestForecastFetchedAt;

  void _ensureScores(AppState app) {
    final key =
        '${app.weatherEvaluationHour}|${app.selectedSports.map((sport) => '$sport:${app.plannerLocationOf(sport) ?? '-'}').join('|')}';
    if (_key == key && _scoresFuture != null) return;
    _key = key;
    _latestForecastFetchedAt = null;
    _scoresFuture = _loadScores(app);
  }

  Future<Map<String, List<int?>?>> _loadScores(AppState app) async {
    final result = <String, List<int?>?>{};
    for (final sport in app.selectedSports) {
      final location = app.plannerLocationOf(sport);
      if (location == null) {
        result[sport] = null;
        continue;
      }
      try {
        final forecast = await app.forecastForLocation(location);
        if (_latestForecastFetchedAt == null ||
            forecast.fetchedAt.isAfter(_latestForecastFetchedAt!)) {
          _latestForecastFetchedAt = forecast.fetchedAt;
        }
        result[sport] = app.weeklyScoresFromForecast(
          sport,
          forecast,
          hour: app.weatherEvaluationHour,
        );
      } catch (_) {
        result[sport] = null;
      }
    }
    return result;
  }

  static Widget _mark(int? score) {
    if (score == null) {
      return const Center(
        child: AppText('—', style: TextStyle(color: Colors.grey)),
      );
    }
    final color = ScoreColors.of(score);
    final symbol = score >= 70 ? 'O' : (score >= 40 ? '△' : 'X');
    return Center(
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withAlpha(45),
          shape: BoxShape.circle,
        ),
        child: AppText(
          symbol,
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    _ensureScores(app);
    final scheme = Theme.of(context).colorScheme;
    final now = koreaNow();

    return FutureBuilder<Map<String, List<int?>?>>(
      future: _scoresFuture,
      builder: (context, snapshot) {
        final rows = snapshot.data ?? <String, List<int?>?>{};
        final ready = snapshot.connectionState == ConnectionState.done;
        final recommend = List<String?>.generate(7, (day) {
          String? best;
          var bestScore = 39;
          var hasAnyForecastScore = false;
          rows.forEach((sport, values) {
            if (values == null || values.length <= day) return;
            final score = values[day];
            if (score == null) return;
            hasAnyForecastScore = true;
            if (score > bestScore) {
              best = sport;
              bestScore = score;
            }
          });
          if (!hasAnyForecastScore) return null; // 조회 실패/범위 밖은 휴식으로 위장하지 않는다.
          return best ?? '휴식'; // 실제 조회 점수가 모두 낮을 때만 휴식을 추천한다.
        });

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const AiWorkoutPlannerCard(),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle(
                      icon: Icons.grid_view_rounded,
                      text: '실제 예보 기반 요일별 운동 적합도',
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      '종목별 선택 장소의 Open-Meteo 7일 예보 · 매일 ${app.weatherEvaluationHour.toString().padLeft(2, '0')}:00 KST 기준 · 분석 화면과 같은 장소/점수 계산',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (_latestForecastFetchedAt != null)
                      AppText(
                        '예보 조회 시각: ${koreanWeatherTime(_latestForecastFetchedAt!)} KST',
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (!ready)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (app.selectedSports.isEmpty)
                      const AppText('먼저 운동 종목을 등록해주세요.')
                    else if (rows.isNotEmpty &&
                        rows.values.every((v) => v == null))
                      Column(
                        children: [
                          const AppText('날씨 예보를 불러오지 못했어요. 임의 점수는 표시하지 않습니다.'),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final sport in sportsInDisplayOrder(
                                app.selectedSports,
                              ))
                                OutlinedButton(
                                  onPressed: () => context.push(
                                    AppRoutes.locationsPath(sport),
                                  ),
                                  child: AppText('$sport 장소 확인'),
                                ),
                            ],
                          ),
                        ],
                      )
                    else ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 14,
                          columns: [
                            const DataColumn(label: AppText('종목 · 선택 장소')),
                            for (var day = 0; day < 7; day++)
                              DataColumn(
                                label: AppText(
                                  _dayLabel(now.add(Duration(days: day))),
                                ),
                              ),
                          ],
                          rows: [
                            for (final sport in sportsInDisplayOrder(rows.keys))
                              DataRow(
                                cells: [
                                  DataCell(
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(sportIcon(sport), size: 16),
                                            const SizedBox(width: 5),
                                            AppText(sport),
                                          ],
                                        ),
                                        AppText(
                                          app.plannerLocationOf(sport) ??
                                              '장소 미설정',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (var day = 0; day < 7; day++)
                                    DataCell(
                                      _mark(
                                        rows[sport] != null &&
                                                rows[sport]!.length > day
                                            ? rows[sport]![day]
                                            : null,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Wrap(
                        spacing: 12,
                        children: [
                          AppText('O 좋음'),
                          AppText('△ 보통'),
                          AppText('X 주의'),
                          AppText('— 조회 불가'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const SectionTitle(
                        icon: Icons.recommend_outlined,
                        text: '날짜별 추천 운동',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var day = 0; day < 7; day++)
                            Expanded(
                              child: _RecommendCell(
                                day: _dayLabel(now.add(Duration(days: day))),
                                sport: recommend[day],
                                isToday: day == 0,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!ready) const SizedBox.shrink(),
          ],
        );
      },
    );
  }

  String _dayLabel(DateTime date) =>
      '${date.month}/${date.day}\n${const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1]}';
}

class _RecommendCell extends StatelessWidget {
  const _RecommendCell({
    required this.day,
    required this.sport,
    required this.isToday,
  });
  final String day;
  final String? sport;
  final bool isToday;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unavailable = sport == null;
    final rest = sport == '휴식';
    final color = unavailable || rest ? scheme.outline : sportColor(sport!);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(rest ? 20 : 35),
        borderRadius: BorderRadius.circular(12),
        border: isToday ? Border.all(color: scheme.primary, width: 2) : null,
      ),
      child: Column(
        children: [
          AppText(
            day,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Icon(
            unavailable
                ? Icons.cloud_off_outlined
                : rest
                ? Icons.hotel_rounded
                : sportIcon(sport!),
            size: 20,
            color: color,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText(
              unavailable ? '조회 불가' : sport!,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
