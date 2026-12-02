import 'package:flutter/material.dart';

import '../ranking/ranking_data.dart';
import 'workout_qr_session.dart';

/// 개인 운동 티어: 5개 메인 티어 × V~I 5개 세부 단계.
/// XP는 QR 참가 인증이 서버/저장소에서 확인된 뒤에만 지급된다.
class WorkoutTier {
  const WorkoutTier({
    required this.name,
    required this.division,
    required this.minimumXp,
    required this.colorValue,
    required this.description,
  });

  /// 메인 티어 이름: 브론즈 / 실버 / 골드 / 마스터 / 챌린저
  final String name;
  /// 같은 티어 안의 단계. V가 시작 단계, I가 가장 높은 단계다.
  final String division;
  final int minimumXp;
  final int colorValue;
  final String description;

  String get displayName => '$name $division';
  Color get color => Color(colorValue);

  static final List<WorkoutTier> all = _buildAll();

  static List<WorkoutTier> _buildAll() {
    const groups = <({String name, int color, String description})>[
      (name: '브론즈', color: 0xFFB87950, description: '운동 인증을 꾸준히 쌓고 있어요.'),
      (name: '실버', color: 0xFFB8C4D3, description: '안정적인 운동 습관을 만들고 있어요.'),
      (name: '골드', color: 0xFFE1B84D, description: '꾸준한 참여로 높은 활동성을 보여줘요.'),
      (name: '마스터', color: 0xFFB16AE8, description: '꾸준함과 성실한 운동 기록을 갖췄어요.'),
      (name: '챌린저', color: 0xFFE9C66B, description: '최상위 활동 단계에 도달했어요.'),
    ];
    const divisions = ['V', 'IV', 'III', 'II', 'I'];
    final result = <WorkoutTier>[];
    for (var groupIndex = 0; groupIndex < groups.length; groupIndex++) {
      final group = groups[groupIndex];
      for (var divisionIndex = 0; divisionIndex < divisions.length; divisionIndex++) {
        result.add(WorkoutTier(
          name: group.name,
          division: divisions[divisionIndex],
          minimumXp: (groupIndex * 5 + divisionIndex) * 100,
          colorValue: group.color,
          description: group.description,
        ));
      }
    }
    return List.unmodifiable(result);
  }

  static WorkoutTier forXp(int xp) {
    final safeXp = xp < 0 ? 0 : xp;
    return all.lastWhere((tier) => safeXp >= tier.minimumXp);
  }

  static int indexForXp(int xp) => all.indexOf(forXp(xp));

  static WorkoutTier? nextForXp(int xp) {
    final index = indexForXp(xp);
    return index >= all.length - 1 ? null : all[index + 1];
  }

  static double progressForXp(int xp) {
    final current = forXp(xp);
    final next = nextForXp(xp);
    if (next == null) return 1;
    return ((xp - current.minimumXp) / (next.minimumXp - current.minimumXp))
        .clamp(0.0, 1.0)
        .toDouble();
  }

  static int xpToNext(int xp) {
    final next = nextForXp(xp);
    if (next == null) return 0;
    return (next.minimumXp - xp).clamp(0, next.minimumXp).toInt();
  }

  /// 기본 참여 XP와 결과/거리 보너스. 공개 랭킹 점수에는 반영하지 않는다.
  static int xpForSession(WorkoutQrSession session) {
    var xp = 20;
    if (session.isRunning) {
      xp += switch (session.distance) {
        RunningDistance.five => 4,
        RunningDistance.ten => 7,
        RunningDistance.half => 10,
        RunningDistance.full => 13,
        null => 0,
      };
    } else {
      final own = session.teamScore ?? 0;
      final opponent = session.opponentScore ?? 0;
      if (own > opponent) {
        xp += 5;
      } else if (own == opponent) {
        xp += 3;
      }
    }
    return xp;
  }
}
