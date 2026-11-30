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

  const password = 'FixturePass123!';
  test(
    'two devices share profile and calendar; operator edits are visible after refresh',
    () async {
      final a = repo(), b = repo(), op = repo();
      await a.signUp('공용회원1', 'shared1@example.test', password, true);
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
      await a.signUp('공용회원2', 'shared2@example.test', password, true);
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
    await a.signUp('공용회원3', 'shared3@example.test', password, true);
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
      await shared.migrateLocalAccount('migrate@example.test', password);
      expect(shared.current!.common['bio'], '기존 소개');
      expect(local.value, original);
      final other = repo();
      await other.login('migrate@example.test', password, true);
      expect(other.current!.sports, ['런닝']);
      await expectLater(
        shared.migrateLocalAccount('migrate@example.test', password),
        throwsA(isA<SharedApiFailure>()),
      );
      expect(local.value, original);
    },
  );
  test('demo edits remain local and do not become shared members', () async {
    final demo = repo();
    await demo.useDemo('demo-running');
    await demo.save(demo.current!.copyWith(nickname: '시연전용'));
    expect(demo.current!.isDemo, isTrue);
    expect(demo.isOperator, isFalse);
    final op = repo();
    await op.loginOperator(password);
    expect(op.managedMembers.any((p) => p.nickname == '시연전용'), isFalse);
  });
  test(
    'remote mapped recruitment and QR work between two clients without exposing member email',
    () async {
      final host = repo(), guest = repo();
      await host.signUp('QR주최자', 'qrhost@example.test', password, true);
      await guest.signUp('QR참가자', 'qrguest@example.test', password, true);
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
      expect(device.operations.workoutSessions.single.attendeeIds.length, 2);
    },
  );
}
