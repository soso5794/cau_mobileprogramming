import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:exercise_assist/league/local_league.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/ranking/ranking_data.dart';
import 'package:exercise_assist/running/running_record.dart';

void bind(
  LocalLeague l,
  String id, {
  bool demo = false,
  bool admin = false,
  bool shared = false,
}) => l.bind(id, isOperator: admin, isDemo: demo, shared: shared);

class FailingStore extends MemoryMemberStore {
  bool fail = false;
  Completer<void>? pending;
  @override
  Future<void> write(String value) async {
    if (pending != null) await pending!.future;
    if (fail) throw StateError('disk full');
    await super.write(value);
  }
}

LeagueRow cup(String id) => {
  'id': id,
  'name': '학교 대회',
  'sport': 'basketball',
  'place': '학교 코트',
  'rules': '리그전',
  'requirements': '학생',
  'start': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
  'minutes': 60,
};
Future<LocalLeague> demoLeague({MemberStore? store}) async {
  final l = LocalLeague(store: store);
  bind(l, 'captain', demo: true);
  await l.restore();
  expect(await l.seedDemo(), isTrue);
  return l;
}

void main() {
  test(
    'captain submission, operator confirmation, correction and cancellation derive once',
    () async {
      final l = await demoLeague();
      expect(l.standings().first.wins, 5);
      expect(await l.submitScore('game-basketball-5', 0, 50, 40), isTrue);
      expect(l.standings().first.wins, 5);
      expect(await l.confirmScore('game-basketball-5', 1), isFalse);
      expect(
        await l.confirmScore('game-basketball-5', 1, simulation: true),
        isTrue,
      );
      expect(l.standings().first.wins, 6);
      expect(
        await l.confirmScore('game-basketball-5', 1, simulation: true),
        isFalse,
      );
      expect(await l.submitScore('game-basketball-5', 0, 1, 2), isFalse);
      expect(await l.submitScore('game-basketball-5', 2, 1, 2), isTrue);
      expect(l.standings().first.wins, 5);
      expect(
        await l.confirmScore('game-basketball-5', 3, simulation: true),
        isTrue,
      );
      expect(l.standings().first.losses, 1);
      expect(await l.cancelGame('game-basketball-5'), isTrue);
      expect(l.standings().first.losses, 0);
      expect(
        l.events().any((e) => e.id == 'league-g-game-basketball-5'),
        isFalse,
      );
    },
  );
  test(
    'device restart restores, demos and login modes remain isolated',
    () async {
      final store = MemoryMemberStore();
      final l = await demoLeague(store: store);
      await l.participate('upcoming', true);
      await l.participate('upcoming', true);
      final next = LocalLeague(store: store);
      bind(next, 'captain', demo: true);
      await next.restore();
      expect(next.events().where((e) => e.id == 'league-t-upcoming').length, 1);
      expect(next.standings().first.wins, 5);
      bind(next, 'normal');
      expect(next.list('teams'), isEmpty);
      await next.createTeam('우리 팀', RankingSport.soccer);
      bind(next, 'other');
      expect(next.list('teams').length, 1);
      bind(next, 'other', shared: true);
      expect(next.list('teams'), isEmpty);
      bind(next, 'another-demo', demo: true);
      expect(next.list('teams'), isEmpty);
    },
  );
  test('team join applications require captain approval and can be cancelled or rejected', () async {
    final l = LocalLeague();
    bind(l, 'captain');
    await l.restore();
    expect(
      await l.createTeam(
        '캠퍼스 농구팀',
        RankingSport.basketball,
        intro: '주 2회 함께 연습해요.',
        region: '서울 동작구',
        maxMembers: 3,
      ),
      isTrue,
    );
    final teamId = l.list('teams').single['id'] as String;

    bind(l, 'applicant-a');
    expect(
      await l.requestTeamJoin(
        teamId,
        applicantName: '신청자 A',
        message: '함께 운동하고 싶어요.',
      ),
      isTrue,
    );
    expect(l.list('teams').single['members'], ['captain']);
    expect(l.teamApplicationStatus(teamId, 'applicant-a'), 'pending');
    expect(
      await l.requestTeamJoin(teamId, applicantName: '신청자 A'),
      isFalse,
    );
    final applicationA = l.list('teams').single['applications'] as List;
    final applicationAId = (applicationA.single as Map)['id'] as String;
    expect(await l.cancelTeamApplication(teamId, applicationAId), isTrue);
    expect(l.teamApplicationStatus(teamId, 'applicant-a'), 'cancelled');

    bind(l, 'applicant-b');
    expect(await l.requestTeamJoin(teamId, applicantName: '신청자 B'), isTrue);
    final applicationB = l.list('teams').single['applications'] as List;
    final applicationBId = (applicationB.last as Map)['id'] as String;
    bind(l, 'captain');
    expect(l.applicationsForActor(incoming: true).length, 1);
    expect(
      await l.respondTeamApplication(teamId, applicationBId, approve: false),
      isTrue,
    );
    expect(l.teamApplicationStatus(teamId, 'applicant-b'), 'rejected');

    bind(l, 'applicant-c');
    expect(await l.requestTeamJoin(teamId, applicantName: '신청자 C'), isTrue);
    final applicationC = l.list('teams').single['applications'] as List;
    final applicationCId = (applicationC.last as Map)['id'] as String;
    bind(l, 'applicant-c');
    expect(
      await l.respondTeamApplication(teamId, applicationCId, approve: true),
      isFalse,
    );
    bind(l, 'captain');
    expect(
      await l.respondTeamApplication(teamId, applicationCId, approve: true),
      isTrue,
    );
    expect(l.list('teams').single['members'], ['captain', 'applicant-c']);
    expect(l.teamApplicationStatus(teamId, 'applicant-c'), 'approved');
    bind(l, 'applicant-c');
    expect(await l.leaveTeam(teamId), isTrue);
    expect(l.list('teams').single['members'], ['captain']);
    bind(l, 'captain');
    expect(await l.leaveTeam(teamId), isFalse);
  });

  test('team captain can edit details and remove members within capacity rules', () async {
    final l = LocalLeague();
    bind(l, 'captain');
    await l.restore();
    expect(
      await l.createTeam(
        '캠퍼스 팀',
        RankingSport.basketball,
        intro: '처음 소개',
        region: '서울',
        maxMembers: 3,
      ),
      isTrue,
    );
    final teamId = l.list('teams').single['id'] as String;

    bind(l, 'applicant');
    expect(await l.requestTeamJoin(teamId, applicantName: '가입자'), isTrue);
    final applicationId =
        ((l.list('teams').single['applications'] as List).single as Map)['id']
            as String;
    bind(l, 'captain');
    expect(
      await l.respondTeamApplication(teamId, applicationId, approve: true),
      isTrue,
    );
    expect(
      await l.updateTeam(
        teamId,
        name: '수정 팀',
        intro: '새로운 소개',
        region: '서울 동작구',
        maxMembers: 1,
      ),
      isFalse,
    );
    bind(l, 'applicant');
    expect(
      await l.updateTeam(
        teamId,
        name: '권한 없는 수정',
        intro: '',
        region: '',
        maxMembers: 10,
      ),
      isFalse,
    );
    bind(l, 'captain');
    expect(
      await l.updateTeam(
        teamId,
        name: '수정 팀',
        intro: '새로운 소개',
        region: '서울 동작구',
        maxMembers: 4,
      ),
      isTrue,
    );
    expect(l.list('teams').single['name'], '수정 팀');
    expect(await l.removeTeamMember(teamId, 'captain'), isFalse);
    expect(await l.removeTeamMember(teamId, 'applicant'), isTrue);
    expect(l.list('teams').single['members'], ['captain']);
    bind(l, 'applicant');
    expect(await l.removeTeamMember(teamId, 'captain'), isFalse);
  });

  test('permissions and invalid result reject without mutation', () async {
    final l = LocalLeague();
    bind(l, 'host');
    await l.restore();
    await l.createTeam('홈 팀', RankingSport.basketball);
    final home = l.list('teams').single['id'];
    bind(l, 'guest');
    await l.createTeam('원정 팀', RankingSport.basketball);
    final away = l.list('teams').last['id'];
    bind(l, 'host');
    expect(await l.saveTournament(cup('cup')), isTrue);
    final game = {
      ...cup('game'),
      'tournament': 'cup',
      'home': home,
      'away': away,
    };
    expect(await l.saveGame(game), isTrue);
    bind(l, 'outsider');
    expect(await l.submitScore('game', 0, 10, 9), isFalse);
    expect(await l.cancelGame('game'), isFalse);
    expect(await l.saveTournament(cup('cup')), isFalse);
    bind(l, 'guest');
    expect(await l.submitScore('game', 0, 10, 10), isFalse);
    expect(await l.submitScore('game', 0, -1, 10), isFalse);
    expect(await l.submitScore('game', 0, 10, 9), isTrue);
    expect(await l.confirmScore('game', 1, simulation: true), isFalse);
    bind(l, 'operator', admin: true);
    expect(await l.confirmScore('game', 1), isTrue);
    expect(await l.tournamentStatus('cup', 'finished'), isTrue);
    expect(await l.submitScore('game', 2, 2, 1), isFalse);
  });
  test('a single operator approval finalizes all submitted ranking-tournament scores', () async {
    final l = LocalLeague();
    bind(l, 'host');
    await l.restore();
    expect(await l.createTeam('홈 축구팀', RankingSport.soccer), isTrue);
    final home = l.list('teams').single['id'] as String;

    bind(l, 'guest');
    expect(await l.createTeam('원정 축구팀', RankingSport.soccer), isTrue);
    // 같은 기기의 팀은 모든 계정에 보이므로 이름으로 찾는다.
    final away =
        l.list('teams').singleWhere((t) => t['name'] == '원정 축구팀')['id']
            as String;

    bind(l, 'host');
    expect(
      await l.saveTournament({
        ...cup('rank-cup'),
        'sport': 'soccer',
        'tournamentType': 'ranking',
      }),
      isTrue,
    );

    final game = {
      ...cup('rank-game'),
      'tournament': 'rank-cup',
      'home': home,
      'away': away,
      'start': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
    };
    expect(await l.saveGame(game), isTrue);
    bind(l, 'guest');
    expect(await l.submitScore('rank-game', 0, 3, 1), isTrue);
    expect(l.list('games').single['status'], 'pending');
    bind(l, 'operator', admin: true);
    expect(
      await l.confirmScore('rank-game', 1),
      isFalse,
      reason: '랭킹전은 경기별 승인 없이 대회 단위로 한 번만 심사한다.',
    );

    bind(l, 'host');
    expect(await l.tournamentStatus('rank-cup', 'finished'), isTrue);
    expect(l.certificationQueue.length, 1);
    expect(l.standings(officialOnly: true), isEmpty);

    // Even an operator cannot certify their own event; one independent operator decision is enough.
    bind(l, 'host', admin: true);
    expect(
      await l.reviewTournamentCertification('rank-cup', approve: true),
      isFalse,
    );
    bind(l, 'operator', admin: true);
    expect(
      await l.reviewTournamentCertification(
        'rank-cup',
        approve: true,
        note: '최종 결과 확인 완료',
      ),
      isTrue,
    );
    expect(l.list('games').single['status'], 'confirmed');
    expect(l.standings(officialOnly: true).length, 2);
    expect(l.list('tournaments').single['certificationStatus'], 'approved');

    bind(l, 'host');
    expect(await l.tournamentStatus('rank-cup', 'open'), isTrue);
    expect(l.list('tournaments').single['certificationStatus'], 'pending');
    expect(l.standings(officialOnly: true), isEmpty);
  });

  test('ranking tournament cannot finish until every match result is submitted', () async {
    final l = LocalLeague();
    bind(l, 'host');
    await l.restore();
    await l.createTeam('홈 팀', RankingSport.soccer);
    final home = l.list('teams').single['id'] as String;
    bind(l, 'guest');
    await l.createTeam('원정 팀', RankingSport.soccer);
    final away =
        l.list('teams').singleWhere((t) => t['name'] == '원정 팀')['id'] as String;
    bind(l, 'host');
    await l.saveTournament({...cup('rank-pending'), 'sport': 'soccer', 'tournamentType': 'ranking'});
    await l.saveGame({
      ...cup('rank-pending-game'),
      'tournament': 'rank-pending',
      'home': home,
      'away': away,
      'start': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
    });
    expect(await l.tournamentStatus('rank-pending', 'finished'), isFalse);
    bind(l, 'guest');
    expect(await l.submitScore('rank-pending-game', 0, 2, 1), isTrue);
    bind(l, 'host');
    expect(await l.tournamentStatus('rank-pending', 'finished'), isTrue);
  });

  test('tournament end datetime cannot be earlier than its start datetime', () async {
    final l = LocalLeague();
    bind(l, 'host');
    await l.restore();
    final start = DateTime(2026, 12, 10, 18);
    expect(
      await l.saveTournament({
        ...cup('invalid-end-date'),
        'start': start.toIso8601String(),
        'endDate': DateTime(2026, 12, 10, 17, 59).toIso8601String(),
      }),
      isFalse,
    );
    expect(l.list('tournaments'), isEmpty);
  });

  test('tournament stores selected end time exactly, including midnight', () async {
    final store = MemoryMemberStore();
    final l = LocalLeague(store: store);
    bind(l, 'host');
    await l.restore();
    final start = DateTime(2026, 12, 10, 18, 0);
    final end = DateTime(2026, 12, 11, 0, 0);
    expect(
      await l.saveTournament({
        ...cup('same-day-end-time'),
        'start': start.toIso8601String(),
        'endDate': end.toIso8601String(),
      }),
      isTrue,
    );
    final saved = DateTime.parse(
      l.list('tournaments').single['endDate'] as String,
    );
    expect(saved, end);

    // New-format midnight values must not be mistaken for old date-only data.
    final restored = LocalLeague(store: store);
    bind(restored, 'host');
    await restored.restore();
    expect(
      DateTime.parse(
        restored.list('tournaments').single['endDate'] as String,
      ),
      end,
    );
    l.dispose();
    restored.dispose();
  });

  test('DEMO approval certifies only the isolated sample ranking tournament', () async {
    final l = await demoLeague();
    final sample = l.list('tournaments').singleWhere(
      (t) => t['id'] == 'cup-soccer',
    );
    expect(sample['tournamentType'], 'ranking');
    expect(sample['status'], 'finished');
    expect(sample['certificationStatus'], 'pending');

    expect(await l.demoApproveTournamentCertification('cup-soccer'), isTrue);
    final approved = l.list('tournaments').singleWhere(
      (t) => t['id'] == 'cup-soccer',
    );
    expect(approved['certificationStatus'], 'approved');
    expect(approved['demoCertification'], isTrue);
    expect(approved['certificationNote'], contains('실제 공인 심사 아님'));
    expect(
      l.list('games').where((g) => g['tournament'] == 'cup-soccer').every(
        (g) => g['status'] == 'confirmed',
      ),
      isTrue,
    );
    expect(
      l.standings(tournament: 'cup-soccer', officialOnly: true),
      hasLength(2),
    );

    // Reopening a DEMO-approved ranking tournament clears its demo approval.
    expect(await l.tournamentStatus('cup-soccer', 'open'), isTrue);
    final reopened = l.list('tournaments').singleWhere(
      (t) => t['id'] == 'cup-soccer',
    );
    expect(reopened['certificationStatus'], 'pending');
    expect(reopened.containsKey('demoCertification'), isFalse);
  });

  test('legacy DEMO tournament data gains an end date and ranking-review path', () async {
    final store = MemoryMemberStore();
    final seeded = await demoLeague(store: store);
    final root = Map<String, dynamic>.from(jsonDecode(store.value!) as Map);
    final workspace = Map<String, dynamic>.from(
      root['demo:local:captain'] as Map,
    );
    final tournaments = (workspace['tournaments'] as List)
        .map((t) => Map<String, dynamic>.from(t as Map))
        .toList();
    final oldSoccerCup = tournaments.singleWhere(
      (t) => t['id'] == 'cup-soccer',
    );
    oldSoccerCup
      ..remove('endDate')
      ..remove('endDateTimeVersion')
      ..remove('tournamentType')
      ..remove('certificationStatus');
    final oldBasketballCup = tournaments.singleWhere(
      (t) => t['id'] == 'cup-basketball',
    );
    oldBasketballCup
      ..['endDate'] = DateTime(2026, 12, 9).toIso8601String()
      ..remove('endDateTimeVersion');
    workspace['tournaments'] = tournaments;
    root['demo:local:captain'] = workspace;
    store.value = jsonEncode(root);

    final restored = LocalLeague(store: store);
    bind(restored, 'captain', demo: true);
    await restored.restore();
    final migrated = restored.list('tournaments').singleWhere(
      (t) => t['id'] == 'cup-soccer',
    );
    expect(migrated['endDate'], isA<String>());
    expect(DateTime.parse(migrated['endDate'] as String).hour, 23);
    expect(DateTime.parse(migrated['endDate'] as String).minute, 59);
    expect(migrated['tournamentType'], 'ranking');
    expect(migrated['certificationStatus'], 'pending');
    final migratedDateOnly = restored.list('tournaments').singleWhere(
      (t) => t['id'] == 'cup-basketball',
    );
    expect(DateTime.parse(migratedDateOnly['endDate'] as String).hour, 23);
    expect(DateTime.parse(migratedDateOnly['endDate'] as String).minute, 59);
    expect(await restored.demoApproveTournamentCertification('cup-soccer'), isTrue);

    seeded.dispose();
    restored.dispose();
  });

  test('DEMO approval is unavailable outside a DEMO workspace', () async {
    final l = LocalLeague();
    bind(l, 'regular-member');
    await l.restore();
    expect(await l.demoApproveTournamentCertification('cup-soccer'), isFalse);
  });

  test('general tournaments remain local and legacy tournaments default to general', () async {
    final l = LocalLeague();
    bind(l, 'host');
    await l.restore();
    expect(await l.saveTournament(cup('general-cup')), isTrue);
    final tournament = l.list('tournaments').single;
    expect(tournament['tournamentType'], 'general');
    expect(tournament['certificationStatus'], 'not_required');
    expect(tournament['endDate'], isA<String>());
    final savedEnd = DateTime.parse(tournament['endDate'] as String);
    final savedStart = DateTime.parse(tournament['start'] as String);
    expect(savedEnd.year, savedStart.year);
    expect(savedEnd.month, savedStart.month);
    expect(savedEnd.day, savedStart.day);
    expect(savedEnd.hour, 23);
    expect(savedEnd.minute, 59);
    expect(l.certificationQueue, isEmpty);
    expect(l.standings(officialOnly: true), isEmpty);
  });

  test(
    'calendar follows participation, schedule edits, cancellation and member ownership',
    () async {
      final l = await demoLeague();
      expect(await l.participate('upcoming', true), isTrue);
      final t = l.list('tournaments').firstWhere((t) => t['id'] == 'upcoming');
      final later = DateTime.now().add(const Duration(days: 5));
      // 종료 일시는 시작 이후여야 하므로 같은 날 23:59로 둔다.
      expect(
        await l.saveTournament({
          ...t,
          'start': later.toIso8601String(),
          'endDate': DateTime(later.year, later.month, later.day, 23, 59)
              .toIso8601String(),
        }),
        isTrue,
      );
      expect(
        l.events().singleWhere((e) => e.id == 'league-t-upcoming').start,
        later,
      );
      await l.participate('upcoming', false);
      expect(l.events().any((e) => e.id == 'league-t-upcoming'), isFalse);
      await l.tournamentStatus('cup-basketball', 'cancelled');
      expect(l.events().where((e) => e.sport == '농구'), isEmpty);
      expect(
        l
            .standings()
            .where((e) => e.sport == RankingSport.basketball)
            .every((e) => e.games == 0),
        isTrue,
      );
    },
  );
  test(
    'invitation requires recipient acceptance; cancellation removes both calendars',
    () async {
      final l = LocalLeague();
      bind(l, 'a');
      await l.restore();
      final m = {
        ...cup('meeting'),
        'title': '함께 농구',
        'sport': '농구',
        'recipient': 'b',
        'start': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
      };
      expect(await l.invite(m), isTrue);
      expect(l.events(), isEmpty);
      expect(await l.respond('meeting', 'accepted'), isFalse);
      bind(l, 'b');
      expect(await l.respond('meeting', 'accepted'), isTrue);
      expect(l.events().length, 1);
      bind(l, 'a');
      expect(l.events().length, 1);
      expect(await l.respond('meeting', 'cancelled'), isTrue);
      expect(l.events(), isEmpty);
      bind(l, 'b');
      expect(l.events(), isEmpty);
    },
  );
  test(
    'failed writes preserve snapshot; concurrent mutation cannot overwrite it',
    () async {
      final store = FailingStore();
      final l = await demoLeague(store: store);
      final original = store.value;
      store.fail = true;
      expect(await l.participate('upcoming', true), isFalse);
      expect(store.value, original);
      expect(l.events().any((e) => e.id == 'league-t-upcoming'), isFalse);
      store.fail = false;
      store.pending = Completer<void>();
      final saving = l.participate('upcoming', true);
      expect(await l.createTeam('추가 팀', RankingSport.soccer), isFalse);
      await l.restore();
      store.pending!.complete();
      expect(await saving, isTrue);
      expect(l.events().any((e) => e.id == 'league-t-upcoming'), isTrue);
    },
  );
  test('corrupt store is preserved and writes rejected', () async {
    final store = MemoryMemberStore()..value = 'broken json';
    final l = LocalLeague(store: store);
    bind(l, 'a');
    await l.restore();
    expect(l.ready, isFalse);
    expect(await l.createTeam('새 팀', RankingSport.soccer), isFalse);
    expect(store.value, 'broken json');
  });
  test(
    'running calendar and exact-distance rankings retain real source; examples excluded for normal users',
    () {
      RunningRecord run(String id, double meters, {bool example = false}) =>
          RunningRecord(
            id: id,
            origin: 'Health Connect',
            title: '공원 러닝',
            start: DateTime(2026, 1, 1, 10),
            end: DateTime(2026, 1, 1, 10, 26, 30),
            meters: meters,
            recordingMethod: 1,
            isExample: example,
          );
      final records = [
        run('5k', 5000),
        run('6k', 6000),
        run('demo', 5000, example: true),
      ];
      final entries = runningStandings(records, 'a', '러너');
      expect(entries.length, 1);
      expect(entries.single.seconds, 1590);
      expect(entries.single.distance, RunningDistance.five);
      expect(runningCalendar(records).first.notes, contains('Health Connect'));
      expect(runningCalendar(records).first.completed, isTrue);
    },
  );
}
