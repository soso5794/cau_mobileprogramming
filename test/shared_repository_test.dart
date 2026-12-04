import 'package:exercise_assist/members/email_verification.dart';
import 'package:exercise_assist/group_merge/merge_model.dart';
import 'package:exercise_assist/features/workout_qr_session.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:exercise_assist/map/recruitment_pins.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:exercise_assist/shared/shared_api.dart';
import 'package:exercise_assist/shared/shared_member_repository.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/admin/operations_data.dart';
import 'package:exercise_assist/calendar/workout_event.dart';
import 'package:exercise_assist/ranking/ranking_data.dart';

void main() {
  late Process server;
  late Uri base;
  final clients = <SharedApi>[];
  setUpAll(() async {
    server = await Process.start('node', ['test/support/shared_server.mjs']);
    server.stderr.drain<void>();
    final line = await server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    base = Uri.parse('http://127.0.0.1:${(jsonDecode(line) as Map)['port']}');
  });
  tearDownAll(() async {
    for (final c in clients) {
      c.client.close();
    }
    server.kill();
    await server.exitCode;
  });
  SharedMemberRepository repo({MemberStore? local, MemberStore? session}) {
    final api = SharedApi(baseUrl: base);
    clients.add(api);
    return SharedMemberRepository(
      store: local ?? MemoryMemberStore(),
      sessionStore: session ?? MemoryMemberStore(),
      api: api,
    );
  }

  Future<EmailProof> proofFor(
    SharedMemberRepository repository,
    String email,
  ) async {
    final challenge = await repository.requestEmailVerification(email);
    final response = await repository.api.client.get(
      base.resolve('/test-mail').replace(queryParameters: {'email': email}),
    );
    return EmailProof(
      email: email,
      challengeId: challenge.id,
      code: (jsonDecode(response.body) as Map)['code'] as String,
    );
  }

  Future<void> verifiedSignup(
    SharedMemberRepository repository,
    String name,
    String email,
    String password,
    bool agreed,
  ) async {
    await repository.signUp(
      name,
      email,
      password,
      agreed,
      emailProof: await proofFor(repository, email),
    );
    expect(repository.emailVerified, isTrue);
  }

  const password = 'FixturePass123!';
  test(
    'shared running order is assigned by server and survives another client and edit',
    () async {
      final op = repo(), other = repo();
      await op.loginOperator(password);
      await other.loginOperator(password);
      SportRankingEntry entry(String id, {int? order}) => SportRankingEntry(
        id: id,
        sport: RankingSport.running,
        name: '공용 러너 $id',
        distance: RunningDistance.five,
        seconds: 1000,
        achievedAt: DateTime(2026, 11, 20),
        registrationOrder: order,
      );
      await op.saveSportRanking(entry('order-z', order: 999));
      final firstOrder = op.operations.sportRankings.single.registrationOrder!;
      expect(firstOrder, isNot(999));
      await other.refreshRankings();
      await other.saveSportRanking(entry('order-a', order: 1));
      await op.refreshRankings();
      await op.saveSportRanking(entry('order-z', order: 999));
      await other.refreshRankings();
      final rows = rankSportEntries(
        other.operations.sportRankings,
        RankingSport.running,
      );
      expect(rows.map((r) => r.entry.id), ['order-z', 'order-a']);
      expect(rows.map((r) => r.rank), [1, 2]);
      expect(rows.first.entry.registrationOrder, firstOrder);
      expect(rows.last.entry.registrationOrder, firstOrder + 1);
      await op.deleteSportRanking('order-z');
      await op.deleteSportRanking('order-a');
    },
  );
  test(
    'two devices share profile and calendar; operator edits are visible after refresh',
    () async {
      final a = repo(), b = repo(), op = repo();
      await verifiedSignup(a, '공용회원1', 'shared1@example.test', password, true);
      await a.save(
        a.current!.copyWith(
          onboarding: 'complete',
          sports: ['농구'],
          events: [
            WorkoutEvent(
              id: 'e',
              title: '훈련',
              sport: '농구',
              start: DateTime(2026, 12, 1, 18),
              minutes: 60,
            ),
          ],
        ),
      );
      await b.login('shared1@example.test', password, true);
      expect(b.current!.events.single.title, '훈련');
      await op.loginOperator(password);
      expect(op.isOperator, isTrue);
      expect(op.managedMembers.any((p) => p.id == a.current!.id), isTrue);
      await op.saveRanking(
        const RankingEntry(id: 'shared-rank', name: '공용회원1', count: 5),
      );
      await b.refresh();
      expect(b.operations.rankings.single.count, 5);
      await expectLater(
        b.saveRanking(
          const RankingEntry(id: 'forged', name: '해커회원', count: 999),
        ),
        throwsA(isA<MemberFailure>()),
      );
    },
  );
  test(
    'remembered server session restores on a new repository; logout revokes it',
    () async {
      final session = MemoryMemberStore(),
          a = repo(session: MemoryMemberStore());
      await verifiedSignup(a, '공용회원2', 'shared2@example.test', password, true);
      final b = repo(session: session);
      await b.login('shared2@example.test', password, true);
      final saved = session.value;
      final c = repo(session: session);
      await c.restore();
      expect(c.current!.email, 'shared2@example.test');
      await c.logout();
      final stale = MemoryMemberStore()..value = saved;
      final d = repo(session: stale);
      await d.restore();
      expect(d.current, isNull);
    },
  );
  test('stale client cannot overwrite profile from another device', () async {
    final a = repo(), b = repo();
    await verifiedSignup(a, '공용회원3', 'shared3@example.test', password, true);
    await b.login('shared3@example.test', password, false);
    await a.save(a.current!.copyWith(common: {'bio': '첫 기기의 새 소개'}));
    await expectLater(
      b.save(b.current!.copyWith(common: {'bio': '오래된 화면'})),
      throwsA(
        isA<SharedApiFailure>().having((e) => e.code, 'code', 'CONFLICT'),
      ),
    );
    await b.refresh();
    expect(b.current!.common['bio'], '첫 기기의 새 소개');
  });
  test(
    'local account migration preserves the complete original store and cannot overwrite shared account',
    () async {
      final local = MemoryMemberStore();
      final legacy = MemberRepository(
        store: local,
        hasher: PasswordHasher(iterations: 1000),
      );
      await legacy.signUp('이전회원', 'migrate@example.test', password, true);
      await legacy.save(
        legacy.current!.copyWith(common: {'bio': '기존 소개'}, sports: ['런닝']),
      );
      final original = local.value;
      final shared = repo(local: local);
      final migrationProof = await proofFor(shared, 'migrate@example.test');
      await shared.migrateLocalAccount(
        'migrate@example.test',
        password,
        emailProof: migrationProof,
      );
      expect(shared.current!.common['bio'], '기존 소개');
      expect(local.value, original);
      final other = repo();
      await other.login('migrate@example.test', password, true);
      expect(other.current!.sports, ['런닝']);
      await expectLater(
        shared.migrateLocalAccount(
          'migrate@example.test',
          password,
          emailProof: migrationProof,
        ),
        throwsA(isA<SharedApiFailure>()),
      );
      expect(local.value, original);
    },
  );
  test('shared DEMO edits persist in an isolated server workspace', () async {
    final session = MemoryMemberStore();
    final demo = repo(session: session);
    await demo.useDemo('demo-running');
    await demo.save(demo.current!.copyWith(nickname: '시연전용'));
    final restored = repo(session: session);
    await restored.restore();
    expect(restored.current!.id, demo.current!.id);
    expect(restored.current!.nickname, '시연전용');
    expect(restored.current!.isDemo, isTrue);
    expect(restored.isOperator, isFalse);
    final other = repo();
    await other.useDemo('demo-running');
    expect(other.current!.id, isNot(demo.current!.id));
    expect(other.current!.nickname, isNot('시연전용'));
    expect(other.matchingProfiles.any((p) => p.nickname == '시연전용'), isFalse);
  });
  test(
    'remote mapped recruitment and QR work between two clients without exposing member email',
    () async {
      final host = repo(), guest = repo();
      await verifiedSignup(
        host,
        'QR주최자',
        'qrhost@example.test',
        password,
        true,
      );
      await verifiedSignup(
        guest,
        'QR참가자',
        'qrguest@example.test',
        password,
        true,
      );
      await host.save(
        host.current!.copyWith(
          onboarding: 'complete',
          sports: ['농구'],
          savedLocations: {
            '농구': ['학교 코트'],
          },
        ),
      );
      final day = DateTime.now().add(const Duration(days: 2));
      final start = DateTime(day.year, day.month, day.day, 18);
      await host.publishRecruitment(
        RecruitmentInput(
          sport: '농구',
          start: start,
          end: start.add(const Duration(hours: 1)),
          place: '학교 코트',
          minPeople: 2,
          maxPeople: 6,
          intensity: '보통',
          fields: {},
          details: '',
          allowMerge: false,
          location: const RecruitmentLocation(
            name: '학교 코트',
            latitude: 37.5,
            longitude: 127,
          ),
        ),
        const RecruitmentDraft('주말 농구 모집', '농구화 지참'),
        ownerId: host.current!.id,
      );
      await guest.refresh();
      final post = guest.operations.posts.first;
      expect(post.recruitmentInput!.start, start);
      expect(recruitmentPins([post]).single.latitude, 37.5);
      expect(post.authorId, isNot(host.current!.email));
      expect(guest.matchingProfiles.every((p) => p.email.isEmpty), isTrue);
      expect(host.matchingProfiles.any((p) => p.nickname == 'QR주최자'), isFalse);
      final now = DateTime.now();
      await host.createWorkoutQrSession(
        WorkoutQrSession(
          id: 'remote-qr',
          sport: '농구',
          teamName: '우리팀',
          opponentName: '상대팀',
          place: '학교 코트',
          hostId: host.current!.id,
          matchAt: now,
          issuedAt: now,
          teamScore: 15,
          opponentScore: 10,
        ),
      );
      final canonical = host.operations.workoutSessions.single;
      final decoded = WorkoutQrSession.fromQrPayload(canonical.toQrPayload());
      await guest.confirmWorkoutQrSession(decoded);
      expect(guest.current!.tierExperiencePoints, 25);
      expect(guest.current!.events.single.completed, isTrue);
      await expectLater(
        guest.confirmWorkoutQrSession(decoded),
        throwsA(isA<MemberFailure>()),
      );
      final device = repo();
      await device.login('qrhost@example.test', password, true);
      expect(device.current!.savedLocations['농구'], ['학교 코트']);
      expect(device.current!.tierExperiencePoints, 25);
      expect(device.operations.workoutSessions.single.attendeeIds.length, 1);
      expect(
        device.current!.events
            .where((e) => e.id.startsWith('qr-host-event-'))
            .single
            .completed,
        isTrue,
      );
      expect(device.current!.events.where((e) => e.isRecruitment).length, 1);
    },
  );
  test(
    'shared merge crosses independent clients and preserves fingerprint through ID masking and local time conversion',
    () async {
      final a = repo(), b = repo(), guest = repo(), observer = repo();
      await verifiedSignup(a, '병합주최A', 'merge-a@example.test', password, true);
      await verifiedSignup(b, '병합주최B', 'merge-b@example.test', password, true);
      await verifiedSignup(
        guest,
        '병합참가자',
        'merge-guest@example.test',
        password,
        true,
      );
      await verifiedSignup(
        observer,
        '병합외부인',
        'merge-outsider@example.test',
        password,
        true,
      );
      final day = DateTime.now().add(const Duration(days: 4));
      final start = DateTime(day.year, day.month, day.day, 18);
      final input = RecruitmentInput(
        sport: '농구',
        start: start,
        end: start.add(const Duration(hours: 2)),
        place: '병합 코트',
        minPeople: 3,
        maxPeople: 6,
        intensity: '보통',
        fields: {'경기 방식': '3대3'},
        details: '물 지참',
        allowMerge: true,
        location: const RecruitmentLocation(
          name: '병합 코트',
          latitude: 37.5,
          longitude: 127,
        ),
      );
      await a.publishRecruitment(
        input,
        const RecruitmentDraft('A 모집', '함께 운동'),
        ownerId: a.current!.id,
      );
      final first = a.operations.posts.first.id;
      expect(
        a.current!.events.where((e) => e.isRecruitment).single.recruitmentId,
        first,
      );
      await guest.refresh();
      await guest.changeParticipation(first, true);
      expect(
        guest.current!.events
            .where((e) => e.isRecruitment)
            .single
            .recruitmentId,
        first,
      );
      await b.publishRecruitment(
        input,
        const RecruitmentDraft('B 모집', '함께 운동'),
        ownerId: b.current!.id,
      );
      final second = b.operations.posts.first.id;
      await a.refresh();
      final candidate = assessGroups([
        for (final id in [first, second])
          a.operations.posts.firstWhere((p) => p.id == id),
      ])!;
      await a.requestMerge(candidate, '물 지참, 2분 휴식');
      final request = a.operations.mergeRequests.first;
      expect(
        a.current!.events.where((e) => e.isRecruitment).single.recruitmentId,
        first,
      );
      await b.refresh();
      final bRequest = b.operations.mergeRequests.first;
      expect(bRequest.currentCandidate(b.operations.posts), isNotNull);
      expect(bRequest.fingerprint, request.fingerprint);
      expect(
        jsonEncode(b.operations.toJson()),
        isNot(contains(a.current!.email)),
      );
      await observer.refresh();
      expect(observer.operations.mergeRequests, isEmpty);
      await b.respondMerge(request.id, 1, 'counter', terms: '물 지참, 3분 휴식');
      await expectLater(
        a.respondMerge(request.id, 1, 'accept'),
        throwsA(isA<SharedApiFailure>()),
      );
      await a.refresh();
      expect(a.operations.mergeRequests.first.revision, 2);
      await a.respondMerge(request.id, 2, 'accept');
      await guest.refresh();
      expect(
        guest.operations.mergeRequests.first.currentCandidate(
          guest.operations.posts,
        ),
        isNotNull,
      );
      await guest.respondMerge(request.id, 2, 'accept');
      await b.refresh();
      final merged = b.operations.posts.singleWhere(
        (p) => p.id == 'merged-${request.id}',
      );
      expect(merged.attendees.length, 3);
      expect(merged.recruitmentInput!.details, '물 지참, 3분 휴식');
      expect(
        b.operations.posts.any((p) => [first, second].contains(p.id)),
        isFalse,
      );
      expect(b.operations.mergeRequests.first.state, 'completed');
      for (final participant in [a, b, guest]) {
        await participant.refresh();
        final event = participant.current!.events
            .where((e) => e.isRecruitment)
            .single;
        expect(event.recruitmentId, merged.id);
        expect(event.start, merged.recruitmentInput!.start);
      }
      await observer.refresh();
      expect(observer.current!.events.where((e) => e.isRecruitment), isEmpty);
      final otherDevice = repo();
      await otherDevice.login('merge-a@example.test', password, true);
      expect(otherDevice.operations.mergeRequests.first.state, 'completed');
      expect(
        otherDevice.current!.events
            .where((e) => e.isRecruitment)
            .single
            .recruitmentId,
        merged.id,
      );
      expect(
        otherDevice.operations.posts.any((p) => p.id == merged.id),
        isTrue,
      );
    },
  );
}
