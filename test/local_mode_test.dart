import 'package:exercise_assist/ai/ai_gateway.dart';
import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/group_merge/merge_ai.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/shared/local_samples.dart';
import 'package:exercise_assist/shared/local_services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

void main() {
  group('로컬 대체 서비스', () {
    test('비밀번호 재설정: 화면용 인증번호로만 한 번 통과', () async {
      final reset = LocalPasswordResetService();
      final id = await reset.request('user-1');
      final code = reset.codeFor(id)!;
      expect(code, matches(RegExp(r'^\d{6}$')));
      await expectLater(reset.verify('user-1', id, code == '000000' ? '111111' : '000000'),
          throwsA(isA<MemberFailure>()));
      await reset.verify('user-1', id, code);
      await expectLater(reset.verify('user-1', id, code), throwsA(isA<MemberFailure>()));
    });

    test('운영자: 비밀번호가 맞아야 토큰, 로그아웃하면 만료', () async {
      final gate = LocalAdminGateway(password: 'pw-1234');
      await expectLater(gate.login('wrong'), throwsA(isA<MemberFailure>()));
      final token = await gate.login('pw-1234');
      await gate.verify(token);
      await gate.logout(token);
      await expectLater(gate.verify(token), throwsA(isA<MemberFailure>()));
    });

    test('AI 코치: 통증 질문은 진료를 먼저 권하고, 표시 문구가 붙는다', () async {
      expect(localCoachReply('무릎이 아파요'), contains('병원'));
      final reply = await LocalAiGateway().answer(const [
        AiTurn('러닝 준비운동 알려줘', fromUser: true),
      ]);
      expect(reply, contains(LocalAiGateway.notice));
    });

    test('모집글 초안: 입력값으로 만들고 형식 제한을 지킨다', () {
      final start = DateTime.now().add(const Duration(days: 1));
      final input = RecruitmentInput(
        sport: '농구', start: start, end: start.add(const Duration(hours: 2)),
        place: '보라매공원', minPeople: 4, maxPeople: 6, intensity: '보통',
        fields: const {'경기 방식': '3대3'}, details: '공 있어요', allowMerge: true,
      );
      final draft = localRecruitmentDraft(input);
      expect(draft.title, contains('보라매공원'));
      expect(draft.title.length, lessThanOrEqualTo(60));
      expect(draft.body, contains('공 있어요'));
      expect(draft.conditions, ['경기 방식: 3대3']);
    });

    test('장소 검색: 앱 속 장소·주요 장소에서 찾는다', () {
      expect(localPlaceSearch('흑석로').map((l) => l.name), contains('중앙대학교 서울캠퍼스'));
      expect(localPlaceSearch('보라매').first.name, '보라매공원');
      expect(localPlaceSearch('없는장소이름'), isEmpty);
    });

    test('병합 검토: 반대 조건은 conflict, 아니면 needs_review', () async {
      expect((await MergeAi.review(['휴식 없음', '휴식 필요'])).verdict, 'conflict');
      expect((await MergeAi.review(['물 지참', '조끼 준비'])).verdict, 'needs_review');
    });
  });

  group('예시 회원 모집글', () {
    test('모두 앱 규칙을 통과하고 지도 좌표가 있다', () {
      final now = DateTime.now();
      for (final p in localSamplePosts(now)) {
        expect(p.recruitmentInput!.validate(now: now), isNull, reason: p.id);
        expect(p.validate(), isNull, reason: p.id);
        expect(p.recruitmentInput!.location, isNotNull);
        expect(p.sourceLabel, '예시 회원');
      }
    });

    test('한 번만 채우고, 로컬 계정이 실제로 참가할 수 있다', () async {
      final app = makeApp();
      await app.members.initialize();
      final repo = app.members.repository;
      await repo.ensureLocalSamplePosts(DateTime.now());
      final count = repo.operations.posts.length;
      await repo.ensureLocalSamplePosts(DateTime.now());
      expect(repo.operations.posts.length, count);

      await app.members.useDemo('demo-basketball');
      await repo.changeParticipation('${localSamplePrefix}boramae-3v3', true);
      final post = repo.operations.posts.firstWhere((p) => p.id == '${localSamplePrefix}boramae-3v3');
      expect(post.attendees, contains('demo-basketball'));
    });
  });
}
