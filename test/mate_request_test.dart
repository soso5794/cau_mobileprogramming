import 'package:exercise_assist/admin/operations_data.dart';
import 'package:exercise_assist/features/mate_request.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/notifications/notification_center.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

void main() {
  test('mate request JSON keeps its state and proposed schedule', () {
    final created = DateTime.utc(2026, 12, 4, 4);
    final scheduled = DateTime.utc(2026, 12, 6, 9, 30);
    final request = MateRequest(
      id: 'mate-test',
      senderId: 'a@example.com',
      recipientId: 'b@example.com',
      senderNickname: '보낸이',
      recipientNickname: '받는이',
      sport: '농구',
      message: '주말에 같이 운동해요.',
      status: 'schedule_proposed',
      createdAt: created,
      updatedAt: created,
      scheduledAt: scheduled,
      place: '중앙대학교 체육관',
      minutes: 90,
      proposedBy: 'a@example.com',
    );

    final restored = MateRequest.fromJson(request.toJson());
    expect(restored.status, 'schedule_proposed');
    expect(restored.scheduledAt, scheduled.toLocal());
    expect(restored.place, '중앙대학교 체육관');
    expect(restored.minutes, 90);
    expect(restored.proposedBy, 'a@example.com');
    expect(restored.involves('b@example.com'), isTrue);
  });

  test('mate state changes generate account-scoped app inbox notices', () async {
    final sender = MemberProfile(
      id: 'sender@example.com',
      email: 'sender@example.com',
      nickname: '보낸이',
      onboarding: 'complete',
    );
    final created = DateTime.now();
    final pending = MateRequest(
      id: 'mate-notice',
      senderId: sender.id,
      recipientId: 'receiver@example.com',
      senderNickname: '보낸이',
      recipientNickname: '받는이',
      sport: '농구',
      message: '같이 운동해요.',
      status: 'pending',
      createdAt: created,
      updatedAt: created,
    );
    final accepted = MateRequest(
      id: pending.id,
      senderId: pending.senderId,
      recipientId: pending.recipientId,
      senderNickname: pending.senderNickname,
      recipientNickname: pending.recipientNickname,
      sport: pending.sport,
      message: pending.message,
      status: 'accepted',
      createdAt: pending.createdAt,
      updatedAt: created.add(const Duration(minutes: 1)),
    );
    final center = NotificationCenter();
    center.observe(
      sender,
      OperationsData(mateRequests: [pending]),
      sharedMode: true,
      isOperator: false,
    );
    expect(center.items, isEmpty);
    center.observe(
      sender,
      OperationsData(mateRequests: [accepted]),
      sharedMode: true,
      isOperator: false,
    );
    expect(center.items, hasLength(1));
    expect(center.items.single.kind, 'mate_accepted');
    await center.flush();
    center.dispose();
  });

  test('local members must agree before a shared calendar event is created', () async {
    final repository = MemberRepository(
      store: MemoryMemberStore(),
      hasher: TestHasher(),
    );

    await repository.signUp('회원에이', 'mate-a@example.com', 'test1234', true);
    final aId = repository.current!.id;
    await repository.save(repository.current!.copyWith(
      onboarding: 'complete',
      sports: ['농구'],
      favorites: {'농구'},
      common: {'region': '서울 동작구', 'times': '주말 오전'},
    ));

    await repository.signUp('회원비', 'mate-b@example.com', 'test1234', true);
    final bId = repository.current!.id;
    await repository.save(repository.current!.copyWith(
      onboarding: 'complete',
      sports: ['농구'],
      favorites: {'농구'},
      common: {'region': '서울 동작구', 'times': '주말 오전'},
    ));

    await repository.login('mate-a@example.com', 'test1234', true);
    await repository.requestMate(bId, '농구', '주말에 같이 농구해요.');
    final requestId = repository.operations.mateRequests.single.id;

    await repository.login('mate-b@example.com', 'test1234', true);
    await repository.respondMate(requestId, 'accept');
    final proposedAt = DateTime.now().add(const Duration(days: 2));
    await repository.respondMate(
      requestId,
      'propose',
      scheduledAt: proposedAt,
      place: '중앙대학교 체육관',
      minutes: 90,
    );
    expect(repository.current!.events.where((e) => e.id == 'mate-$requestId'), isEmpty);

    await repository.login('mate-a@example.com', 'test1234', true);
    await repository.respondMate(requestId, 'confirm');
    expect(repository.operations.mateRequests.single.status, 'confirmed');
    expect(repository.current!.events.where((e) => e.id == 'mate-$requestId'), hasLength(1));

    await repository.login('mate-b@example.com', 'test1234', true);
    final counterpartEvent = repository.current!.events.singleWhere(
      (e) => e.id == 'mate-$requestId',
    );
    expect(counterpartEvent.place, '중앙대학교 체육관');
    expect(counterpartEvent.minutes, 90);
    expect(counterpartEvent.start, proposedAt);
    expect(repository.current!.id, bId);
    expect(aId, isNot(bId));
  });
}
