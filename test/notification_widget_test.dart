import 'package:exercise_assist/group_merge/merge_model.dart';
import 'package:exercise_assist/group_merge/merge_screen.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';
import 'support/l10n_finders.dart';

void main() {
  testWidgets(
    'real local merge request -> bell -> read -> history -> badge gone',
    (tester) async {
      final app = makeApp();
      final vm = app.members;
      await vm.initialize();
      final day = DateTime.now().add(const Duration(days: 3));
      final start = DateTime(day.year, day.month, day.day, 18);
      final input = RecruitmentInput(
        sport: '농구',
        start: start,
        end: start.add(const Duration(hours: 2)),
        place: '코트',
        minPeople: 2,
        maxPeople: 6,
        intensity: '보통',
        fields: const {'경기 방식': '3대3'},
        details: '',
        allowMerge: true,
        location: const RecruitmentLocation(
          name: '코트',
          latitude: 37.5,
          longitude: 126.9,
        ),
      );
      expect(await vm.useDemo('demo-basketball'), isTrue);
      expect(
        await vm.publishRecruitment(
          input,
          const RecruitmentDraft('A', 'A'),
          ownerId: 'demo-basketball',
        ),
        isTrue,
      );
      final a = vm.operations.posts.first;
      expect(await vm.useDemo('demo-soccer'), isTrue);
      expect(
        await vm.publishRecruitment(
          input,
          const RecruitmentDraft('B', 'B'),
          ownerId: 'demo-soccer',
        ),
        isTrue,
      );
      final b = vm.operations.posts.first;
      expect(await vm.useDemo('demo-basketball'), isTrue);
      expect(await vm.requestMerge(assessGroups([a, b])!, ''), isTrue);
      expect(await vm.useDemo('demo-soccer'), isTrue);
      expect(app.notifications.unreadCount, 1);
      await openApp(tester, app, location: '/sports');
      final bell = find.byKey(const Key('notification-inbox'));
      expect(
        tester
            .widget<Badge>(
              find.descendant(of: bell, matching: find.byType(Badge)),
            )
            .isLabelVisible,
        isTrue,
      );
      await keyTap(tester, 'notification-inbox');
      await tap(tester, find.text('모임 병합 요청'));
      expect(find.byType(MergeRequestScreen), findsOneWidget);
      expect(app.notifications.unreadCount, 0);
      await tapBack(tester);
      await tester.pumpAndSettle();
      expect(find.text('읽지 않은 알림이 없어요.'), findsOneWidget);
      await keyTap(tester, 'notification-filter-all');
      expect(find.text('모임 병합 요청'), findsOneWidget);
      await tapBack(tester);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Badge>(
              find.descendant(of: bell, matching: find.byType(Badge)),
            )
            .isLabelVisible,
        isFalse,
      );
      await app.notifications.flush();
      expect(tester.takeException(), isNull);
    },
  );
}
