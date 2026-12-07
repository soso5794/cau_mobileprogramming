import 'package:exercise_assist/league/local_league.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> waitForExamples(LocalLeague l) async {
  for (var i = 0; i < 20 && l.data['examplesVersion'] != 1; i++) {
    await l.ensureExamples();
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(l.data['examplesVersion'], LocalLeague.examplesVersion);
}

void main() {
  test(
    'example teams, tournaments and games are added once and stay valid',
    () async {
      final store = MemoryMemberStore();
      final l = LocalLeague(store: store, seedExamples: true);
      l.bind('me', isOperator: false, isDemo: false, shared: false);
      await l.restore();
      await waitForExamples(l);

      final teams = l.list('teams'), cups = l.list('tournaments');
      expect(teams.length, 6);
      expect(teams.where((t) => t['sport'] == 'basketball').length, 3);
      expect(cups.length, 4);
      expect(cups.map((c) => c['sport']).toSet(), {
        'basketball',
        'soccer',
        'running',
      });
      expect(cups.where((c) => c['status'] == 'open').length, 3);
      expect(l.list('games').length, 7);
      expect([...teams, ...cups].every((r) => r['example'] == true), isTrue);
      expect(teams.any((t) => t['captain'] == 'me'), isFalse);

      // Running again never duplicates rows.
      expect(await l.ensureExamples(), isFalse);
      expect(l.list('teams').length, 6);

      // The saved snapshot passes the same validation as real data.
      final reopened = LocalLeague(store: store);
      reopened.bind('me', isOperator: false, isDemo: false, shared: false);
      await reopened.restore();
      expect(reopened.ready, isTrue);
      expect(reopened.list('tournaments').length, 4);

      // Users can join example tournaments and apply to example teams.
      expect(await l.participate('ex-cup-winter3x3', true), isTrue);
      expect(
        l
            .list('tournaments')
            .firstWhere((t) => t['id'] == 'ex-cup-winter3x3')['participants'],
        contains('me'),
      );
      l.dispose();
      reopened.dispose();
    },
  );

  test('DEMO example data can still be created next to the examples', () async {
    final l = LocalLeague(seedExamples: true);
    l.bind('captain', isOperator: false, isDemo: true, shared: false);
    await l.restore();
    await waitForExamples(l);
    expect(await l.seedDemo(), isTrue);
    expect(l.list('teams').length, 6 + 4);
    expect(l.list('tournaments').where((t) => t['example'] == true).length, 4);
    l.dispose();
  });

  test('without the flag (tests, old builds) nothing is added', () async {
    final l = LocalLeague();
    l.bind('me', isOperator: false, isDemo: false, shared: false);
    await l.restore();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(l.list('teams'), isEmpty);
    l.dispose();
  });
}
