import 'dart:convert';

import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import '../ai/ai_gateway.dart';
import '../ai/ai_settings.dart';
import '../calendar/workout_event.dart';
import '../members/member_models.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import '../routing/app_routes.dart';
import '../theme/app_theme.dart';
import '../weather/weather_forecast.dart';

class PlannedWorkout {
  const PlannedWorkout({
    required this.event,
    required this.score,
    required this.priority,
    required this.reason,
  });
  final WorkoutEvent event;

  /// 실제 예보 입력으로 계산한 운동 환경지수. 분석/주간 표와 동일한 값이다.
  final int score;

  /// 날짜 선호와 일정 간격을 반영해 후보를 고르는 내부 우선순위.
  final int priority;
  final String reason;
}

/// Creates schedule candidates only when real hourly weather exists.
/// weeklyScores remains injectable for pure unit tests; production supplies forecasts.
class AiWorkoutPlanner {
  static List<PlannedWorkout> generate({
    required MemberProfile profile,
    required DateTime now,
    Map<String, List<int?>?>? weeklyScores,
    Map<String, WeatherForecast?>? forecasts,
    Map<String, String>? locations,
    int defaultHour = 18,
  }) {
    final existing = [...profile.events];
    final planned = <PlannedWorkout>[];
    final usedDays = <String>{};
    final preferred = profile.common['times'] ?? '';

    int? scoreFor(String sport, int dayOffset, DateTime day, int hour) {
      if (forecasts != null) {
        final forecast = forecasts[sport];
        if (forecast == null) return null;
        return exerciseScoreFromForecast(sport, forecast, day, hour: hour);
      }
      final scores = weeklyScores?[sport];
      if (scores == null || dayOffset >= scores.length) return null;
      return scores[dayOffset];
    }

    // 종목별 목표 횟수를 먼저 계산하고, 종목 순서대로 한 종목의 주간 계획을
    // 모두 채우지 않도록 라운드로빈으로 배치한다. 따라서 첫 번째 종목이
    // 좋은 예보 날짜를 선점해 나머지 종목이 계획에서 빠지는 현상을 방지한다.
    final activeSports = profile.sports
        .where((sport) => ExerciseConditions.sports.contains(sport))
        .toList(growable: false);
    final targets = <String, int>{
      for (final sport in activeSports)
        sport: _frequency(profile.answers[sport]?['frequency']),
    };
    final counts = <String, int>{for (final sport in activeSports) sport: 0};
    final daysBySport = <String, List<int>>{
      for (final sport in activeSports) sport: <int>[],
    };
    final maxRounds = targets.values.isEmpty
        ? 0
        : targets.values.reduce((a, b) => a > b ? a : b);

    for (var round = 0; round < maxRounds && planned.length < 7; round++) {
      for (final sport in activeSports) {
        if (planned.length >= 7 || counts[sport]! >= targets[sport]!) continue;
        final answers = profile.answers[sport] ?? const <String, String>{};
        final duration = _duration(answers['duration']);
        final place =
            (locations?[sport] ??
                    profile.common['place'] ??
                    profile.common['region'] ??
                    '')
                .trim();
        PlannedWorkout? best;
        var bestPriority = -1;
        var bestDayOffset = -1;

        for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
          final day = DateTime(now.year, now.month, now.day + dayOffset);
          if (!_dayAllowed(day, preferred)) continue;
          if (usedDays.contains(_dayKey(day))) continue;
          if (daysBySport[sport]!.any(
            (value) => (value - dayOffset).abs() <= 1,
          )) {
            continue;
          }
          final hour = defaultHour;
          final start = DateTime(day.year, day.month, day.day, hour);
          if (!start.isAfter(now.add(const Duration(minutes: 15)))) continue;
          // 사용자가 이미 캘린더에 등록한 날은 시간대가 달라도 새 계획을
          // 추가하지 않는다. 하루 한 번의 운동 원칙으로 종목 간 과부하를 줄인다.
          if (existing.any((event) => _dayKey(event.start) == _dayKey(day))) {
            continue;
          }
          final suitability = scoreFor(sport, dayOffset, day, hour);
          if (suitability == null) continue; // 조회 불가 예보에 점수를 만들지 않는다.
          final priority = (suitability + _dayPreference(day, preferred))
              .clamp(0, 120)
              .toInt();
          final event = WorkoutEvent(
            id: 'weather-plan-${now.microsecondsSinceEpoch}-$sport-$dayOffset-$round',
            title: '$sport 맞춤 훈련',
            sport: sport,
            start: start,
            minutes: duration,
            place: place,
            notes: '실제 일주일간 예보 · $hour:00 KST · 운동 환경지수 $suitability점',
          );
          if (existing.any(event.overlaps)) continue;
          if (best == null || priority > bestPriority) {
            best = PlannedWorkout(
              event: event,
              score: suitability,
              priority: priority,
              reason: '실제 날씨 $suitability점 · $sport 장소와 선호 요일 반영',
            );
            bestPriority = priority;
            bestDayOffset = dayOffset;
          }
        }

        if (best == null) continue;
        planned.add(best);
        existing.add(best.event);
        counts[sport] = counts[sport]! + 1;
        daysBySport[sport]!.add(bestDayOffset);
        usedDays.add(_dayKey(best.event.start));
      }
    }
    planned.sort((a, b) => a.event.start.compareTo(b.event.start));
    return List.unmodifiable(planned);
  }

  static int requestedSessionCount(MemberProfile profile) => profile.sports
      .where((sport) => ExerciseConditions.sports.contains(sport))
      .fold<int>(
        0,
        (total, sport) =>
            total + _frequency(profile.answers[sport]?['frequency']),
      );

  static String _dayKey(DateTime day) => '${day.year}-${day.month}-${day.day}';
  static int _frequency(String? value) {
    final match = RegExp(r'\d+').firstMatch(value ?? '');
    if (match == null) return 2;
    return int.parse(match.group(0)!).clamp(1, 4).toInt();
  }

  static int _duration(String? value) {
    final match = RegExp(r'\d+').firstMatch(value ?? '');
    if (match == null) return 45;
    return int.parse(match.group(0)!).clamp(20, 180).toInt();
  }

  static bool _dayAllowed(DateTime date, String preference) {
    final weekday =
        date.weekday >= DateTime.monday && date.weekday <= DateTime.friday;
    if (preference.contains('평일') && !preference.contains('주말')) return weekday;
    if (preference.contains('주말') && !preference.contains('평일')) {
      return !weekday;
    }
    return true;
  }

  static int _dayPreference(DateTime date, String preference) {
    final weekday =
        date.weekday >= DateTime.monday && date.weekday <= DateTime.friday;
    if (preference.contains('평일') && weekday) return 8;
    if (preference.contains('주말') && !weekday) return 8;
    return 0;
  }
}

class AiWorkoutPlannerCard extends StatefulWidget {
  const AiWorkoutPlannerCard({super.key});
  @override
  State<AiWorkoutPlannerCard> createState() => _AiWorkoutPlannerCardState();
}

class _AiWorkoutPlannerCardState extends State<AiWorkoutPlannerCard> {
  List<PlannedWorkout> _preview = const [];
  final Set<String> _selectedPlanIds = <String>{};
  String? _previewOwnerId;
  bool _saving = false;
  bool _generating = false;
  String? _message;
  String? _aiSummary;
  DateTime? _forecastFetchedAt;

  Future<void> _generate(AppState app) async {
    final profile = app.members.profile;
    if (profile == null || _generating || _saving) return;
    final isEnglish = AppLocalizations.of(context).locale.languageCode == 'en';
    final replyLanguage = isEnglish
        ? AiReplyLanguage.english
        : AiReplyLanguage.korean;
    setState(() {
      _generating = true;
      _preview = const [];
      _selectedPlanIds.clear();
      _previewOwnerId = null;
      _message = isEnglish
          ? 'Checking the live weather forecast and your calendar...'
          : '실제 날씨 예보와 일정을 확인하고 있어요.';
      _aiSummary = null;
      _forecastFetchedAt = null;
    });

    String displaySport(String sport) {
      if (!isEnglish) return sport;
      return switch (sport) {
        '농구' => 'Basketball',
        '런닝' => 'Running',
        '축구' => 'Soccer',
        _ => sport,
      };
    }

    final forecasts = <String, WeatherForecast?>{};
    final locations = <String, String>{};
    final unavailable = <String>[];
    for (final sport in profile.sports) {
      if (!ExerciseConditions.sports.contains(sport)) continue;
      final location = app.plannerLocationOf(sport);
      if (location == null) {
        forecasts[sport] = null;
        unavailable.add(
          isEnglish
              ? '${displaySport(sport)}: no saved location'
              : '$sport: 등록된 장소 없음',
        );
        continue;
      }
      locations[sport] = location;
      try {
        forecasts[sport] = await app.forecastForLocation(location);
      } catch (error) {
        forecasts[sport] = null;
        unavailable.add(
          isEnglish
              ? '${displaySport(sport)}: forecast lookup failed'
              : '$sport: $error',
        );
      }
    }

    final fetchedTimes = forecasts.values
        .whereType<WeatherForecast>()
        .map((f) => f.fetchedAt)
        .toList();
    final latestFetch = fetchedTimes.isEmpty
        ? null
        : fetchedTimes.reduce((a, b) => a.isAfter(b) ? a : b);

    final plans = AiWorkoutPlanner.generate(
      profile: profile,
      now: koreaNow(),
      forecasts: forecasts,
      locations: locations,
      defaultHour: app.weatherEvaluationHour,
    );
    String? aiSummary;
    String message;
    if (plans.isEmpty) {
      message = isEnglish
          ? (unavailable.isEmpty
                ? 'No weekly plan could be created because no available time slots were found within the forecast window or they conflict with existing events.'
                : 'No saved location has an available live forecast. Check your saved locations and internet connection.')
          : (unavailable.isEmpty
                ? '예보 범위 안에서 가능한 시간이 없거나 기존 일정과 겹쳐 계획을 만들지 못했어요.'
                : '실제 예보를 확인할 수 있는 장소가 없어요. 등록 장소와 인터넷 연결을 확인해주세요.');
    } else {
      final requested = AiWorkoutPlanner.requestedSessionCount(profile);
      message = isEnglish
          ? 'Created ${plans.length} of $requested requested workout sessions using each sport location and the live 7-day forecast.'
          : '종목별 장소와 실제 7일 예보를 종합해 $requested회 중 ${plans.length}개 계획을 만들었어요.';
      if (plans.length < requested) {
        message += isEnglish
            ? ' Some sessions were not scheduled because of existing events, recovery intervals, or the forecast window.'
            : ' 기존 일정, 종목별 휴식 간격, 예보 범위를 고려해 일부 횟수는 배정하지 않았어요.';
      }
      if (unavailable.isNotEmpty) {
        message += isEnglish
            ? ' Forecast unavailable: ${unavailable.join(' · ')}.'
            : ' 조회 불가: ${unavailable.join(' · ')}.';
      }
      final planPayload = plans
          .map(
            (plan) => {
              'sport': plan.event.sport,
              'date':
                  '${plan.event.start.year}-${plan.event.start.month.toString().padLeft(2, '0')}-${plan.event.start.day.toString().padLeft(2, '0')}',
              'timeKst':
                  '${plan.event.start.hour.toString().padLeft(2, '0')}:00',
              'place': plan.event.place,
              'durationMinutes': plan.event.minutes,
              'weatherScore': plan.score,
              'weatherReason': plan.reason,
            },
          )
          .toList();
      if (!app.usesLocalAi) {
        try {
          final encodedPlans = jsonEncode(planPayload);
          final prompt = isEnglish
              ? '''You are an experienced workout-planning coach. Write your entire explanation in natural English only. Some sport names and weather-reason values in the source data may be Korean; translate their meaning into English rather than repeating Korean text.

The candidate sessions below have already been selected by the app after checking real 7-day weather forecasts and conflicts with the user's existing calendar. Do not add, remove, move, or modify any date, time, location, duration, or score. Keep dates, times, durations, scores, and place names exactly as provided. For each session, explain its practical benefit and any relevant weather or exercise precautions, using only the supplied candidate data. Do not infer weather conditions or forecast details that are not present. Limit the explanation to three concise sentences per session.

Verified candidate sessions:
$encodedPlans'''
              : '''너는 운동 계획 코치야. 다음 후보 일정은 앱이 실제 7일 기상 예보와 일정 충돌 검사를 거쳐 확정한 값이야. 날짜, 시간, 장소, 점수는 수정하거나 새로 만들지 마. 후보 목록에 근거해서 각 계획의 장점과 주의점을 한국어로 3문장 이내로 설명해줘. 실제 날씨 데이터가 아닌 정보를 추측하지 마.

확정된 후보 일정:
$encodedPlans''';
          aiSummary = await app.aiGateway.answer([
            AiTurn(prompt, fromUser: true),
          ], replyLanguage: replyLanguage);
        } on AiFailure catch (error) {
          message += isEnglish
              ? ' AI explanation failed: ${context.tr(error.message)} The rule-based weather schedule is still available.'
              : ' AI 설명 실패: ${error.message} 규칙 기반 날씨 일정은 그대로 사용할 수 있어요.';
        } catch (error) {
          message += isEnglish
              ? ' An AI explanation error occurred ($error), so the rule-based weather schedule was kept.'
              : ' AI 설명 중 오류($error)가 발생해 규칙 기반 날씨 일정을 유지했어요.';
        }
      } else {
        message += isEnglish
            ? ' This build does not include an OpenRouter key, so only the rule-based weather plan was generated.'
            : ' OpenRouter 키가 포함되지 않아 규칙 기반 날씨 계획을 생성했어요.';
      }
    }

    if (!mounted) return;
    setState(() {
      _generating = false;
      _preview = app.members.profile?.id == profile.id ? plans : const [];
      _previewOwnerId = profile.id;
      _selectedPlanIds.clear();
      _message = app.members.profile?.id == profile.id ? message : null;
      _aiSummary = app.members.profile?.id == profile.id ? aiSummary : null;
      _forecastFetchedAt = app.members.profile?.id == profile.id
          ? latestFetch
          : null;
    });
  }

  Future<void> _save(AppState app) async {
    final profile = app.members.profile;
    if (profile == null ||
        profile.id != _previewOwnerId ||
        _saving ||
        _generating)
      return;
    final selected = _preview
        .where((plan) => _selectedPlanIds.contains(plan.event.id))
        .toList(growable: false);
    if (selected.isEmpty) return;
    setState(() => _saving = true);
    final savedIds = <String>{};
    var skipped = 0;
    for (final plan in selected) {
      final current = app.members.profile;
      if (current == null || current.id != profile.id) break;
      // Recheck against the live calendar, including league/running entries.
      if (app.calendarEvents.any(
        (event) => event.id == plan.event.id || event.overlaps(plan.event),
      )) {
        skipped++;
        continue;
      }
      final ok = await app.members.saveEvent(plan.event, ownerId: profile.id);
      if (ok) {
        savedIds.add(plan.event.id);
      } else {
        break;
      }
    }
    if (!mounted) return;
    final error = app.members.error;
    final isEnglish = AppLocalizations.of(context).locale.languageCode == 'en';
    final sameAccount = app.members.profile?.id == profile.id;
    setState(() {
      _saving = false;
      if (!sameAccount) {
        _preview = const [];
        _selectedPlanIds.clear();
        _previewOwnerId = null;
        _message = null;
        _aiSummary = null;
        _forecastFetchedAt = null;
        return;
      }
      final unsaved = selected.length - savedIds.length - skipped;
      _message = isEnglish
          ? '${savedIds.length} workout plans saved to your calendar.'
                '${skipped > 0 ? ' $skipped duplicate or overlapping events were skipped.' : ''}'
                '${unsaved > 0 ? ' $unsaved could not be saved: ${error == null ? 'Please try again.' : context.tr(error)}' : ''}'
          : '${savedIds.length}개의 운동 계획을 내 캘린더에 저장했어요.'
                '${skipped > 0 ? ' 중복되거나 겹치는 일정 $skipped개는 저장하지 않았어요.' : ''}'
                '${unsaved > 0 ? ' 미저장 $unsaved개: ${error ?? '다시 시도해주세요.'}' : ''}';
      _preview = _preview
          .where((plan) => !savedIds.contains(plan.event.id))
          .toList(growable: false);
      _selectedPlanIds.removeAll(savedIds);
      if (_preview.isEmpty) _aiSummary = null;
    });
    if (sameAccount) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: AppText(_message!)));
    }
  }

  Widget _sportLocationSelector(
    BuildContext context,
    AppState app,
    String sport,
  ) {
    final places = app.locationsOf(sport);
    final selected = app.plannerLocationOf(sport);
    final validSelected = selected != null && places.contains(selected)
        ? selected
        : null;
    final selectedHasWeatherCoordinates =
        validSelected != null &&
        app.weatherPlaceForLocation(validSelected) != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 54,
                child: AppText(
                  sport,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey(
                    'weekly-plan-location-$sport-${validSelected ?? 'none'}',
                  ),
                  initialValue: validSelected,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.tr('계획에 사용할 장소'),
                    isDense: true,
                  ),
                  hint: const AppText('장소를 등록해주세요'),
                  items: [
                    for (final place in places)
                      DropdownMenuItem<String>(
                        value: place,
                        child: AppText(
                          app.weatherPlaceForLocation(place) == null
                              ? '$place · 예보 좌표 없음'
                              : place,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: places.isEmpty || _saving || _generating
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              _preview = const [];
                              _selectedPlanIds.clear();
                              _previewOwnerId = null;
                              _message = null;
                              _aiSummary = null;
                              _forecastFetchedAt = null;
                            });
                            app.selectPlannerLocation(sport, value);
                          }
                        },
                ),
              ),
              IconButton(
                tooltip: context.tr('$sport 장소 관리'),
                onPressed: _saving || _generating
                    ? null
                    : () async {
                        await context.push(AppRoutes.locationsPath(sport));
                        if (mounted) setState(() {});
                      },
                icon: const Icon(Icons.edit_location_alt_outlined),
              ),
            ],
          ),
          if (validSelected != null && !selectedHasWeatherCoordinates)
            const Padding(
              padding: EdgeInsets.only(left: 62, top: 2),
              child: AppText(
                '이 장소는 날씨 좌표가 없어요. 지도에서 예보 지원 장소를 저장해주세요.',
                style: TextStyle(fontSize: 10, color: Colors.deepOrange),
              ),
            ),
        ],
      ),
    );
  }

  String _dateLabel(BuildContext context, DateTime date) {
    final weekday = const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1];
    return '${date.month}.${date.day} (${context.tr(weekday)})';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    final scheme = Theme.of(context).colorScheme;
    final isEnglish = AppLocalizations.of(context).locale.languageCode == 'en';
    if (profile == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: AppText(
                    'AI 맞춤형 운동 플래너',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Chip(
                  label: AppText('실제 예보'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 5),
            AppText(
              app.usesLocalAi
                  ? '종목별 장소의 실제 7일 예보와 기존 일정을 바탕으로 계획을 구성합니다. OpenRouter 키가 포함된 빌드에서는 DeepSeek가 계획을 설명합니다.'
                  : '운동 종목마다 장소를 따로 선택하면 각 장소의 실제 7일 예보와 기존 일정을 합쳐 종목별 운동 계획을 구성하고 AI가 이유를 설명합니다.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 12),
            for (final sport in sportsInDisplayOrder(
              profile.sports.where(
                (sport) => ExerciseConditions.sports.contains(sport),
              ),
            ))
              _sportLocationSelector(context, app, sport),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('weekly-plan-generate'),
              onPressed: _saving || _generating ? null : () => _generate(app),
              icon: _generating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: AppText(
                _generating
                    ? '예보 및 계획 분석 중...'
                    : (app.usesLocalAi
                          ? '실시간 날씨 기반 주간 계획 생성'
                          : 'AI 주간 운동 계획 생성'),
              ),
            ),
            if (_message != null &&
                (_previewOwnerId == null || _previewOwnerId == profile.id)) ...[
              const SizedBox(height: 8),
              AppText(
                _message!,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
            if (_forecastFetchedAt != null && _previewOwnerId == profile.id)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: AppText(
                  '예보 조회 시각: ${koreanWeatherTime(_forecastFetchedAt!)} KST',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ),
            if (_aiSummary != null && _previewOwnerId == profile.id) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withAlpha(100),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppText(
                      'AI 코치 설명',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    AppText(_aiSummary!, style: const TextStyle(height: 1.4)),
                  ],
                ),
              ),
            ],
            if (_previewOwnerId == profile.id && _preview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      '추천 일정 ${_selectedPlanIds.length}/${_preview.length}개 선택',
                      key: const Key('weekly-plan-selection-count'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    key: const Key('weekly-plan-select-all'),
                    onPressed: _saving || _generating
                        ? null
                        : () {
                            setState(() {
                              if (_selectedPlanIds.length == _preview.length) {
                                _selectedPlanIds.clear();
                              } else {
                                _selectedPlanIds.addAll(
                                  _preview.map((plan) => plan.event.id),
                                );
                              }
                            });
                          },
                    child: AppText(
                      _selectedPlanIds.length == _preview.length
                          ? '전체 해제'
                          : '전체 선택',
                    ),
                  ),
                ],
              ),
              for (final plan in _preview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    key: ValueKey('weekly-plan-select-${plan.event.id}'),
                    button: true,
                    selected: _selectedPlanIds.contains(plan.event.id),
                    child: Material(
                      color: _selectedPlanIds.contains(plan.event.id)
                          ? AppTheme.selectionLime
                          : scheme.surfaceContainerHighest.withAlpha(110),
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _saving || _generating
                            ? null
                            : () {
                                setState(() {
                                  if (!_selectedPlanIds.add(plan.event.id)) {
                                    _selectedPlanIds.remove(plan.event.id);
                                  }
                                });
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: sportColor(
                                  plan.event.sport,
                                ).withAlpha(35),
                                child: Icon(
                                  sportIcon(plan.event.sport),
                                  size: 18,
                                  color: sportColor(plan.event.sport),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppText(
                                      '${_dateLabel(context, plan.event.start)} · ${plan.event.start.hour.toString().padLeft(2, '0')}:00 · ${context.tr(plan.event.sport)}',
                                      translate: false,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    AppText(
                                      // Translate each value before joining: splitting the
                                      // complete row would break the reason's template.
                                      '${context.tr(plan.event.place)} · ${plan.event.minutes}${isEnglish ? ' min' : '분'} · ${context.tr(plan.reason)}',
                                      translate: false,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AppText(
                                '${plan.score}',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              FilledButton.icon(
                key: const Key('weekly-plan-save-selected'),
                onPressed: _saving || _generating || _selectedPlanIds.isEmpty
                    ? null
                    : () => _save(app),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.calendar_month_rounded),
                label: AppText(
                  _saving
                      ? '캘린더 저장 중...'
                      : '선택한 ${_selectedPlanIds.length}개 일정을 캘린더에 저장',
                ),
              ),
            ],
            const SizedBox(height: 4),
            AppText(
              '날씨 조회 실패·예보 범위 밖인 시간에는 가짜 점수를 만들지 않습니다. 점수는 참고용이며 훈련 처방이 아닙니다.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
