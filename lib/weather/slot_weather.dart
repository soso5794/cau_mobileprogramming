import 'weather_forecast.dart';

/// 모집글 작성: "이 장소, 이 시간"의 예보와 운동 지수, 그리고 더 나은 시간 제안.
class SlotWeather {
  const SlotWeather({
    required this.sample,
    required this.score,
    required this.better,
    required this.betterScore,
  });

  /// 예보 범위(최대 7일) 밖이면 null
  final WeatherSample? sample;

  /// 농구·런닝·축구만 점수가 있다 (다른 종목은 날씨만 보여준다)
  final int? score;

  /// 비 예보(강수확률 50% 이상)이거나 지수가 낮을 때, 같은 날 6~22시 중 더 좋은 시간
  final WeatherSample? better;
  final int? betterScore;

  bool get outOfRange => sample == null;
  bool get rainy => (sample?.rainProbability ?? 0) >= 50;
  bool get needsAlternative => rainy || (score != null && score! < 40);
}

int? _score(String sport, WeatherSample s) =>
    ExerciseConditions.sports.contains(sport)
    ? ExerciseConditions.evaluate(sport, s).score
    : null;

/// [start]는 기기 현지 시각. 예보의 시간 단위(정각)에 맞춰 찾는다.
SlotWeather slotWeather(
  WeatherForecast forecast,
  String sport,
  DateTime start,
) {
  final hour = DateTime(start.year, start.month, start.day, start.hour).toUtc();
  WeatherSample? at;
  for (final s in forecast.hours) {
    if (s.time.toUtc() == hour) at = s;
  }
  if (at == null) {
    return const SlotWeather(
      sample: null,
      score: null,
      better: null,
      betterScore: null,
    );
  }
  final score = _score(sport, at);
  final rainy = (at.rainProbability ?? 0) >= 50;
  if (!rainy && (score == null || score >= 40)) {
    return SlotWeather(
      sample: at,
      score: score,
      better: null,
      betterScore: null,
    );
  }
  // 같은 날 6~22시 중 비 확률이 낮고(50% 미만) 점수가 가장 높은 시간
  WeatherSample? best;
  int bestScore = -1;
  for (final s in forecast.hours) {
    final local = s.time.toLocal();
    if (local.year != start.year ||
        local.month != start.month ||
        local.day != start.day) {
      continue;
    }
    if (local.hour < 6 || local.hour > 22 || s == at) continue;
    if ((s.rainProbability ?? 0) >= 50) continue;
    final v = _score(sport, s) ?? (100 - (s.rainProbability ?? 0).round());
    if (v > bestScore) {
      best = s;
      bestScore = v;
    }
  }
  final current = score ?? (100 - (at.rainProbability ?? 0).round());
  final useful = best != null && bestScore > current;
  return SlotWeather(
    sample: at,
    score: score,
    better: useful ? best : null,
    betterScore: useful && score != null ? bestScore : null,
  );
}
