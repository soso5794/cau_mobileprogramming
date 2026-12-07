import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exercise_assist/shared/shared_api.dart';
import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/group_merge/merge_model.dart';
import 'package:exercise_assist/group_merge/merge_ai.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/member_test_support.dart';

final future = DateTime.now().add(const Duration(days: 3));
final day = DateTime(future.year, future.month, future.day, 18);
RecruitmentInput input({
  int min = 3,
  int max = 6,
  int offset = 0,
  int duration = 120,
  double lat = 37.5,
  bool allow = true,
  String detail = '',
  String mode = '3대3',
}) {
  return RecruitmentInput(
    sport: '농구',
    start: day.add(Duration(minutes: offset)),
    end: day.add(Duration(minutes: offset + duration)),
    place: '코트',
    minPeople: min,
    maxPeople: max,
    intensity: '보통',
    fields: {'경기 방식': mode},
    details: detail,
    allowMerge: allow,
    location: RecruitmentLocation(name: '코트', latitude: lat, longitude: 126.9),
  );
}

RecruitmentPreview post(
  String id, {
  RecruitmentInput? data,
  List<String> members = const [],
}) => RecruitmentPreview(
  id: id,
  authorId: id,
  sport: '농구',
  title: id,
  time: '저녁',
  place: '코트',
  condition: '보통',
  people: '모집 중',
  description: '본문',
  equipment: '준비물',
  isDemo: false,
  recruitmentInput: data ?? input(),
  participantIds: members,
);
void main() {
  test(
    'AI review attaches shared session and targets the common API base URL',
    () async {
      ApiSession.token = 'test-session';
      addTearDown(() => ApiSession.token = null);
      final client = MockClient((request) async {
        expect(
          request.url,
          accountBaseUrl().resolve('/api/group-merge/review'),
        );
        expect(request.headers['Authorization'], 'Bearer test-session');
        return http.Response(
          jsonEncode({
            'verdict': 'needs_review',
            'summary': '조건 확인',
            'conflicts': <String>[],
            'proposals': ['2분 휴식'],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final result = await MergeAi.review(['휴식 없음', '휴식 필요'], client: client);
      expect(result.proposals, ['2분 휴식']);
    },
  );

  test('all valid pair and triple combinations are returned', () {
    final a = post('a', members: ['a1']);
    final b = post('b');
    final c = post('c');
    final d = post('d');
    final results = recommendGroups(a, [a, b, c, d]);
    expect(results.where((r) => r.posts.length == 2).length, 3);
    expect(results.where((r) => r.posts.length == 3).length, 3);
  });
  test('a triple can meet minimum when no pair can', () {
    final a = post('a'), b = post('b'), c = post('c');
    expect(assessGroups([a, b]), isNull);
    expect(recommendGroups(a, [a, b, c]).single.members.length, 3);
  });
  test('reject distance, time, disallowed, different selected options', () {
    final a = post('a', members: ['a1']);
    for (final i in [
      input(lat: 38),
      input(offset: 110),
      input(allow: false),
      input(mode: '5대5'),
    ]) {
      expect(assessGroups([a, post('b', data: i)]), isNull);
    }
  });
  test('unique participant count, max size and full groups', () {
    final a = post('a', members: ['shared']),
        b = post('b', members: ['shared']);
    expect(assessGroups([a, b])!.members.length, 3);
    expect(
      assessGroups([
        a,
        post('b', data: input(min: 3, max: 3), members: ['other']),
      ]),
      isNull,
    );
    expect(assessGroups([a, post('b', data: input(min: 1))]), isNull);
  });
  test('three groups require common time and all-pairs distance', () {
    final a = post('a'),
        b = post('b', data: input(lat: 37.523)),
        c = post('c', data: input(lat: 37.477));
    expect(assessGroups([a, b], requireMinimum: false), isNotNull);
    expect(assessGroups([a, c], requireMinimum: false), isNotNull);
    expect(assessGroups([a, b, c]), isNull);
    final x = post('x', data: input(offset: 0, duration: 60)),
        y = post('y', data: input(offset: 60, duration: 60));
    expect(assessGroups([a, x, y]), isNull);
  });
  test('no AI call for zero or one extra', () async {
    expect((await MergeAi.review(['', ''])).proposals, isEmpty);
    expect((await MergeAi.review(['', '물 지참'])).proposals, ['물 지참']);
  });
  test(
    'local all-person agreement, revised proposal resets votes and persists final merge',
    () async {
      final store = MemoryMemberStore();
      final repo = MemberRepository(store: store, hasher: TestHasher());
      await repo.useDemo('demo-basketball');
      await repo.publishRecruitment(
        input(min: 3, detail: '휴식 없음'),
        const RecruitmentDraft('A', 'A'),
        ownerId: 'demo-basketball',
      );
      final a = repo.operations.posts.first;
      expect(
        repo.current!.events.where((e) => e.isRecruitment).single.recruitmentId,
        a.id,
      );
      await repo.useDemo('demo-running');
      await repo.changeParticipation(a.id, true);
      await repo.useDemo('demo-soccer');
      await repo.publishRecruitment(
        input(min: 3, detail: '휴식 필요'),
        const RecruitmentDraft('B', 'B'),
        ownerId: 'demo-soccer',
      );
      final b = repo.operations.posts.first;
      await repo.useDemo('demo-basketball');
      final c = assessGroups([
        repo.operations.posts.firstWhere((p) => p.id == a.id),
        b,
      ])!;
      await repo.requestMerge(c, '원문 확인 후 2분 휴식');
      var r = repo.operations.mergeRequests.first;
      await repo.useDemo('demo-soccer');
      await repo.respondMerge(r.id, r.revision, 'counter', terms: '3분 휴식');
      r = repo.operations.mergeRequests.first;
      expect(r.approvedIds, ['demo-soccer']);
      expect(r.revision, 2);
      await repo.useDemo('demo-basketball');
      await expectLater(
        repo.respondMerge(r.id, 1, 'accept'),
        throwsA(isA<MemberFailure>()),
      );
      await repo.respondMerge(r.id, 2, 'accept');
      expect(repo.operations.mergeRequests.first.state, 'pending');
      expect(
        repo.current!.events.where((e) => e.isRecruitment).single.recruitmentId,
        a.id,
      );
      await repo.useDemo('demo-running');
      await repo.respondMerge(r.id, 2, 'accept');
      expect(repo.operations.mergeRequests.first.state, 'completed');
      expect(repo.operations.posts.first.merged, isTrue);
      expect(repo.operations.posts.first.attendees.length, 3);
      expect(repo.operations.posts.first.recruitmentInput!.details, '3분 휴식');
      expect(
        repo.operations.posts.any((p) => p.id == a.id || p.id == b.id),
        isFalse,
      );
      final restored = MemberRepository(store: store, hasher: TestHasher());
      await restored.restore();
      expect(restored.operations.mergeRequests.first.state, 'completed');
      expect(restored.operations.posts.first.merged, isTrue);
      for (final owner in ['demo-basketball', 'demo-running', 'demo-soccer']) {
        await restored.useDemo(owner);
        expect(
          restored.current!.events
              .where((e) => e.isRecruitment)
              .single
              .recruitmentId,
          restored.operations.posts.first.id,
        );
      }
    },
  );
  test('participation change expires pending merge', () async {
    final repo = MemberRepository(
      store: MemoryMemberStore(),
      hasher: TestHasher(),
    );
    await repo.useDemo('demo-basketball');
    await repo.publishRecruitment(
      input(min: 2),
      const RecruitmentDraft('A', 'A'),
      ownerId: 'demo-basketball',
    );
    final a = repo.operations.posts.first;
    await repo.useDemo('demo-soccer');
    await repo.publishRecruitment(
      input(min: 2),
      const RecruitmentDraft('B', 'B'),
      ownerId: 'demo-soccer',
    );
    final b = repo.operations.posts.first;
    await repo.useDemo('demo-basketball');
    await repo.requestMerge(assessGroups([a, b])!, '');
    await repo.useDemo('demo-running');
    await repo.changeParticipation(a.id, true);
    expect(repo.operations.mergeRequests.first.state, 'expired');
  });
}
