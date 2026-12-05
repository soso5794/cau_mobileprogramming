import 'package:exercise_assist/group_merge/merge_screen.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

/// AI 모임 병합 추천 화면: 사진 헤더 · 추천 기준 칩 · 후보 영역이 보이고,
/// 좁은 화면 + 큰 글씨에서도 넘치지 않는다.
void main() {
  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 850), 2.0),
  ]) {
    testWidgets('merge recommendations layout at ${size.width} x$scale', (
      tester,
    ) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final start = DateTime.now().add(const Duration(days: 2));
      final day = DateTime(start.year, start.month, start.day, 19);
      final ok = await app.members.publishRecruitment(
        RecruitmentInput(
          sport: '농구',
          start: day,
          end: day.add(const Duration(hours: 1)),
          place: '테스트 코트',
          minPeople: 2,
          maxPeople: 6,
          intensity: '보통',
          fields: const {'경기 방식': '3대3'},
          details: '',
          allowMerge: true,
        ),
        const RecruitmentDraft('병합 화면 확인용 모집', '물 챙겨오기'),
        ownerId: 'demo-basketball',
      );
      expect(ok, isTrue);
      final post = app.members.operations.posts.firstWhere(
        (p) => p.title == '병합 화면 확인용 모집',
      );
      await openApp(
        tester,
        app,
        location: '/community',
        size: size,
        scale: scale,
      );
      openMergeRecommendations(
        tester.element(find.byType(Scaffold).first),
        post.id,
      );
      await tester.pumpAndSettle();
      expect(find.byType(MergeRecommendations), findsOneWidget);
      expect(find.text('병합 화면 확인용 모집'), findsOneWidget);
      expect(find.text('추천 기준'), findsOneWidget);
      // 좁은 화면 + 큰 글씨에서는 아래쪽이 아직 안 만들어져 있으니(lazy) 스크롤해서 확인
      await tester.scrollUntilVisible(
        find.textContaining('병합 후보'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(MergeRecommendations),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('병합 후보'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('현재 조건을 충족하는 모임이 없어요.'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(MergeRecommendations),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
