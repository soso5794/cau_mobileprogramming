import 'dart:async';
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
  test(
    'calendar follows participation, schedule edits, cancellation and member ownership',
    () async {
      final l = await demoLeague();
      expect(await l.participate('upcoming', true), isTrue);
      final t = l.list('tournaments').firstWhere((t) => t['id'] == 'upcoming');
      final later = DateTime.now().add(const Duration(days: 5));
      await l.saveTournament({...t, 'start': later.toIso8601String()});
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
