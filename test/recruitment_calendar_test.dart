import 'dart:convert';
import 'package:exercise_assist/calendar/recruitment_calendar.dart';
import 'package:exercise_assist/calendar/workout_calendar.dart';
import 'package:exercise_assist/calendar/workout_event.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'support/member_test_support.dart';
import 'group_merge_test.dart' show input, post, day;
import 'package:exercise_assist/recruitment/recruitment.dart';

class FailingStore extends MemoryMemberStore {
  bool fail = false;
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('disk full');
    await super.write(value);
  }
}

WorkoutEvent manual(String id) =>
    WorkoutEvent(id: id, title: '개인 연습', sport: '농구', start: day, minutes: 60);

void main() {
  test(
    'local join, cancel, owner deletion preserve personal/QR events across restart',
    () async {
      final store = MemoryMemberStore();
      final repo = MemberRepository(store: store, hasher: TestHasher());
      await repo.useDemo('demo-basketball');
      await repo.save(
        repo.current!.copyWith(
          events: [
            manual('personal'),
            manual('qr-event-old').withCompleted(true),
          ],
        ),
      );
      await repo.publishRecruitment(
        input(),
        const RecruitmentDraft('같이 농구', '본문'),
        ownerId: repo.current!.id,
      );
      final id = repo.operations.posts.first.id;
      await repo.useDemo('demo-running');
      await repo.changeParticipation(id, true);
      await repo.changeParticipation(id, true);
      expect(
        repo.current!.events.where((e) => e.isRecruitment).single.recruitmentId,
        id,
      );
      await repo.changeParticipation(id, false);
      expect(repo.current!.events, isEmpty);
      await repo.changeParticipation(id, true);
      await repo.useDemo('demo-basketball');
      await repo.deleteOwnRecruitment(id);
      final restarted = MemberRepository(store: store, hasher: TestHasher());
      await restarted.restore();
      expect(restarted.current!.events.map((e) => e.id), [
        'personal',
        'qr-event-old',
      ]);
      await restarted.useDemo('demo-running');
      expect(restarted.current!.events, isEmpty);
    },
  );

  test(
    'failed local write changes neither membership nor calendar, old stores backfill safely',
    () async {
      final store = FailingStore();
      final repo = MemberRepository(store: store, hasher: TestHasher());
      await repo.useDemo('demo-basketball');
      await repo.publishRecruitment(
        input(),
        const RecruitmentDraft('같이 농구', '본문'),
        ownerId: repo.current!.id,
      );
      final id = repo.operations.posts.first.id;
      await repo.useDemo('demo-running');
      final saved = store.value;
      store.fail = true;
      await expectLater(repo.changeParticipation(id, true), throwsStateError);
      expect(store.value, saved);
      expect(repo.current!.events, isEmpty);
      expect(
        repo.operations.posts.first.attendees,
        isNot(contains('demo-running')),
      );
      store.fail = false;
      final legacy = jsonDecode(store.value!) as Map<String, dynamic>;
      legacy['profiles']['demo-basketball']['events'] = [
        manual('personal').toJson(),
      ];
      store.value = jsonEncode(legacy);
      final restored = MemberRepository(store: store, hasher: TestHasher());
      await restored.restore();
      await restored.useDemo('demo-basketball');
      expect(restored.current!.events.map((e) => e.id), [
        'personal',
        'recruitment-$id',
      ]);
    },
  );

  test(
    'canonical rescheduling retains completion; overnight events occur on both days',
    () {
      final original = post('a', data: input(offset: 300, duration: 780));
      final first = recruitmentCalendar('a', [manual('personal')], [original]);
      final linked = first.last.withCompleted(true);
      expect(linked.validate(), isNull);
      expect(linked.occursOn(linked.start), isTrue);
      expect(linked.occursOn(linked.end), isTrue);
      final updated = post('a', data: input(offset: 330, duration: 750));
      final next = recruitmentCalendar('a', [first.first, linked], [updated]);
      expect(next.length, 2);
      expect(next.last.start, updated.recruitmentInput!.start);
      expect(next.last.completed, isTrue);
      expect(WorkoutEvent.fromJson(next.last.toJson()).recruitmentId, 'a');
      expect(recruitmentCalendar('a', next, []).single.id, 'personal');
    },
  );

  testWidgets(
    'linked calendar shows overlap and detail action without independent edit/delete',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final repo = app.members.repository;
      await repo.publishRecruitment(
        input(),
        const RecruitmentDraft('같이 농구', '본문'),
        ownerId: repo.current!.id,
      );
      final linked = repo.current!.events.single;
      await app.members.saveEvent(
        manual('personal'),
        ownerId: repo.current!.id,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: WorkoutCalendar(initialDate: day),
              ),
            ),
          ),
        ),
      );
      await keyTap(tester, 'calendar-schedule-toggle-label');
      expect(find.text('모집 연동 일정'), findsOneWidget);
      expect(find.textContaining('같은 시간에 겹치는 일정'), findsNWidgets(2));
      expect(
        find.byKey(Key('calendar-post-${linked.recruitmentId}')),
        findsOneWidget,
      );
      expect(find.byTooltip('일정 수정'), findsOneWidget);
      expect(find.byTooltip('일정 삭제'), findsOneWidget);
      expect(
        await app.members.deleteEvent(linked.id, ownerId: repo.current!.id),
        isFalse,
      );
      expect(repo.current!.events.where((e) => e.isRecruitment).length, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}
