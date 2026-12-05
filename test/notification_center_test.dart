import 'package:exercise_assist/admin/operations_data.dart';
import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/group_merge/merge_model.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/notifications/notification_center.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:flutter_test/flutter_test.dart';

MemberProfile person(String id, {Map<String, bool> preferences = const {}}) =>
    MemberProfile(
      id: id,
      email: '$id@example.com',
      nickname: id,
      onboarding: 'complete',
      notifications: preferences,
    );

MergeRequest request({
  String state = 'pending',
  int revision = 1,
  List<String> approvals = const ['a'],
}) => MergeRequest(
  id: 'merge-1',
  postIds: const ['post-a', 'post-b'],
  fingerprint: 'fixture',
  initiator: 'a',
  requiredIds: const ['a', 'b', 'c'],
  approvedIds: approvals,
  terms: '물 지참',
  revision: revision,
  state: state,
);

OperationsData ops({
  List<MergeRequest> requests = const [],
  List<RecruitmentPreview> posts = const [],
}) => OperationsData(posts: posts, mergeRequests: requests);

RecruitmentPreview post(List<String> participants) => RecruitmentPreview(
  id: 'post-a',
  authorId: 'a',
  sport: '농구',
  title: '농구 모임',
  time: '저녁',
  place: '코트',
  condition: '보통',
  people: '모집 중',
  description: '본문',
  equipment: '준비물',
  isDemo: false,
  participantIds: participants,
  recruitmentInput: RecruitmentInput(
    sport: '농구',
    start: DateTime(2030, 1, 1, 18),
    end: DateTime(2030, 1, 1, 20),
    place: '코트',
    minPeople: 2,
    maxPeople: 6,
    intensity: '보통',
    fields: const {},
    details: '',
    allowMerge: true,
    location: const RecruitmentLocation(
      name: '코트',
      latitude: 37.5,
      longitude: 126.9,
    ),
  ),
);

void observe(
  NotificationCenter center,
  MemberProfile? profile,
  OperationsData data, {
  bool shared = false,
  bool isOperator = false,
}) => center.observe(profile, data, sharedMode: shared, isOperator: isOperator);

class FailingStore implements MemberStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async => throw StateError('disk full');
}

void main() {
  test(
    'observed joined post removal produces one notice, not for completed merge',
    () async {
      final store = MemoryMemberStore();
      final center = NotificationCenter(store: store);
      observe(
        center,
        person('b'),
        ops(
          posts: [
            post(['b']),
          ],
        ),
      );
      await center.flush();
      center.dispose();
      final restored = NotificationCenter(store: store);
      await restored.restore();
      observe(restored, person('b'), ops());
      expect(restored.items.single.kind, 'post_removed');
      observe(restored, person('b'), ops());
      expect(restored.items.length, 1);
      observe(
        restored,
        person('c'),
        ops(
          posts: [
            post(['c']),
          ],
        ),
      );
      observe(
        restored,
        person('c'),
        ops(requests: [request(state: 'completed')]),
      );
      expect(restored.items.map((n) => n.kind), ['merge_completed']);
      await restored.flush();
      restored.dispose();
    },
  );

  test(
    'incoming proposal only, duplicate refresh does not restore read badge',
    () async {
      final center = NotificationCenter();
      final data = ops(requests: [request()]);
      observe(center, person('a'), data);
      expect(center.unreadCount, 0);
      observe(center, person('b'), data);
      expect(center.unreadCount, 1);
      expect(center.items.single.kind, 'merge_request');
      center.markRead(center.items.single.id, ownerKey: center.accountKey!);
      observe(center, person('b'), data);
      expect(center.unreadCount, 0);
      expect(center.items.single.isRead, isTrue);
      await center.flush();
      center.dispose();
    },
  );

  test(
    'counter proposal and completion create new notices, history remains',
    () async {
      final center = NotificationCenter();
      observe(center, person('a'), ops(requests: [request()]));
      observe(
        center,
        person('a'),
        ops(
          requests: [
            request(revision: 2, approvals: ['b']),
          ],
        ),
      );
      expect(center.items.single.kind, 'merge_change');
      center.markAllRead(ownerKey: center.accountKey!);
      observe(
        center,
        person('a'),
        ops(
          requests: [
            request(
              revision: 2,
              state: 'completed',
              approvals: ['a', 'b', 'c'],
            ),
          ],
        ),
      );
      expect(center.unreadCount, 1);
      expect(center.items.first.kind, 'merge_completed');
      expect(center.items.last.isRead, isTrue);
      await center.flush();
      center.dispose();
    },
  );

  test(
    'other participant approval after my approval, not my own action',
    () async {
      final center = NotificationCenter();
      observe(center, person('a'), ops(requests: [request()]));
      observe(
        center,
        person('a'),
        ops(
          requests: [
            request(approvals: ['a', 'b']),
          ],
        ),
      );
      expect(center.items.single.kind, 'merge_approval');
      expect(center.items.single.message, contains('2/3'));
      observe(center, person('b'), ops(requests: [request()]));
      center.markAllRead(ownerKey: center.accountKey!);
      observe(
        center,
        person('b'),
        ops(
          requests: [
            request(approvals: ['a', 'b']),
          ],
        ),
      );
      expect(center.unreadCount, 0);
      await center.flush();
      center.dispose();
    },
  );

  test(
    'read state is persisted and stale account cannot mark another inbox',
    () async {
      final store = MemoryMemberStore();
      final center = NotificationCenter(store: store);
      final data = ops(requests: [request()]);
      observe(center, person('b'), data);
      final oldOwner = center.accountKey!;
      final id = center.items.single.id;
      center.markRead(id, ownerKey: oldOwner);
      observe(center, person('c'), data);
      expect(center.unreadCount, 1);
      center.markRead(id, ownerKey: oldOwner);
      expect(center.unreadCount, 1);
      observe(center, null, data);
      expect(center.items, isEmpty);
      await center.flush();
      center.dispose();
      final restored = NotificationCenter(store: store);
      await restored.restore();
      observe(restored, person('b'), data);
      expect(restored.unreadCount, 0);
      expect(restored.items.single.isRead, isTrue);
      observe(restored, person('c'), data);
      expect(restored.unreadCount, 1);
      observe(restored, person('b'), data, shared: true);
      expect(restored.unreadCount, 1); // distinct data scope
      await restored.flush();
      restored.dispose();
    },
  );

  test(
    'owner join/cancel changes observed once and first snapshot is baseline',
    () async {
      final center = NotificationCenter();
      observe(
        center,
        person('a'),
        ops(
          posts: [
            post(['b']),
          ],
        ),
      );
      expect(center.items, isEmpty);
      // Same headcount, but one joined and another cancelled.
      final next = ops(
        posts: [
          post(['c']),
        ],
      );
      observe(center, person('a'), next);
      expect(
        center.items.map((n) => n.kind),
        unorderedEquals(['join', 'leave']),
      );
      observe(center, person('a'), next);
      expect(center.unreadCount, 2);
      center.markAllRead(ownerKey: center.accountKey!);
      expect(center.unreadCount, 0);
      expect(center.items.length, 2);
      observe(center, person('b'), next);
      expect(center.items, isEmpty);
      await center.flush();
      center.dispose();
    },
  );

  test(
    'master/category preferences suppress observed new events, no retroactive duplicate',
    () async {
      final center = NotificationCenter();
      final data = ops(requests: [request()]);
      observe(center, person('b', preferences: {'enabled': false}), data);
      observe(center, person('b'), data);
      expect(center.items, isEmpty);
      observe(
        center,
        person('b', preferences: {'merge': false}),
        ops(requests: [request(revision: 2)]),
      );
      expect(center.items, isEmpty);
      observe(
        center,
        person('b'),
        ops(requests: [request(state: 'rejected', revision: 2)]),
      );
      expect(center.items.single.kind, 'merge_rejected');
      await center.flush();
      center.dispose();
    },
  );

  test(
    'nonparticipant and operator never get other accounts notifications',
    () async {
      final center = NotificationCenter();
      final data = ops(requests: [request(state: 'expired')]);
      observe(center, person('outsider'), data);
      expect(center.items, isEmpty);
      observe(center, person('b'), data);
      expect(center.items.single.kind, 'merge_expired');
      observe(center, person('b'), data, isOperator: true);
      expect(center.items, isEmpty);
      expect(center.accountKey, isNull);
      await center.flush();
      center.dispose();
    },
  );

  test(
    'failed save is surfaced; corrupt stored data is not overwritten',
    () async {
      final failing = NotificationCenter(store: FailingStore());
      observe(failing, person('b'), ops(requests: [request()]));
      await failing.flush();
      expect(failing.storageError, isNotNull);
      failing.dispose();
      final store = MemoryMemberStore()..value = 'broken json';
      final corrupt = NotificationCenter(store: store);
      await corrupt.restore();
      expect(corrupt.storageError, isNotNull);
      observe(corrupt, person('b'), ops(requests: [request()]));
      await corrupt.flush();
      expect(store.value, 'broken json');
      corrupt.dispose();
    },
  );
}
