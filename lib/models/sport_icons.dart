import 'package:flutter/material.dart';

/// 운동 이름 → 아이콘. 여러 화면에서 같이 쓰려고 따로 뺐다.
IconData sportIcon(String sport) {
  switch (sport) {
    case '농구':
      return Icons.sports_basketball;
    case '러닝':
    case '런닝':
      return Icons.directions_run;
    case '축구':
      return Icons.sports_soccer;
    case '요트':
      return Icons.sailing;
    case '등산':
      return Icons.terrain;
    case '카약':
      return Icons.kayaking;
    case '자전거':
      return Icons.directions_bike;
    default:
      return Icons.fitness_center;
  }
}

/// 운동 이름 → 대표 색. 운동 버튼, Plan 표, 지도, 랭킹 등 모든 화면이 이 색 하나를 쓴다.
/// 기획안 기준: 농구 주황 · 축구 초록 · 러닝 파랑 (서로 헷갈리지 않게 색상 계열을 나눴다).
Color sportColor(String sport) {
  switch (sport) {
    case '농구':
      return const Color(0xFFF97316); // 농구공 주황
    case '러닝':
    case '런닝':
      return const Color(0xFF2563EB); // 러닝 파랑
    case '축구':
      return const Color(0xFF16A34A); // 축구 잔디 초록
    case '요트':
      return const Color(0xFF0EA5E9); // 바다 하늘색
    case '등산':
      return const Color(0xFF65A30D); // 산 올리브
    case '카약':
      return const Color(0xFF0D9488); // 청록
    case '자전거':
      return const Color(0xFF8B5CF6); // 보라
    default:
      return Colors.blueGrey;
  }
}

/// Only actual sport selections use a sport color, not arbitrary option text.
Color? sportSelectionColor(String? sport) => switch (sport) {
  '농구' || '축구' || '러닝' || '런닝' => sportColor(sport!),
  _ => null,
};

/// The three selected sport controls use white labels and icons consistently.
/// Other selection colors (e.g. lime) retain luminance-based foregrounds.
Color sportSelectionForeground(Color color) {
  if (color == sportColor('농구') ||
      color == sportColor('축구') ||
      color == sportColor('러닝')) {
    return Colors.white;
  }
  return color.computeLuminance() > 0.179
      ? const Color(0xFF000000)
      : Colors.white;
}

/// 'All' is a neutral selection, distinct from sports and ordinary options.
Color? filterSelectionColor(String? label) => switch (label) {
  '전체' || '전체 종목' => const Color(0xFF111111),
  _ => sportSelectionColor(label),
};

/// Display order only. Never mutates a profile or adds unselected sports.
/// Both spellings of running occupy the same display position.
List<String> sportsInDisplayOrder(Iterable<String> sports) {
  final values = sports.toList();
  const preferred = ['농구', '런닝', '러닝', '축구'];
  return [
    for (final sport in preferred) ...values.where((value) => value == sport),
    ...values.where((value) => !preferred.contains(value)),
  ];
}
