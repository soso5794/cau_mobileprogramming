import 'local_league.dart';

/// Example teams, tournaments and games so every new user can see how the
/// Team and Tournament features work. Owners are fictional members
/// (`example-…` ids); every row has `example: true`.
Map<String, List<LeagueRow>> exampleLeagueRows(
  DateTime now, {
  bool demo = false,
}) {
  DateTime day(int offset, int hour, [int minute = 0]) =>
      DateTime(now.year, now.month, now.day + offset, hour, minute);
  String iso(DateTime d) => d.toIso8601String();
  List<String> people(String prefix, int count) => [
    for (var i = 1; i <= count; i++) 'example-$prefix-$i',
  ];

  LeagueRow team(
    String id,
    String name,
    String sport,
    String region,
    String intro,
    int members,
    int maxMembers,
  ) {
    final roster = people(id, members);
    return {
      'id': 'ex-team-$id',
      'name': name,
      'sport': sport,
      'captain': roster.first,
      'members': roster,
      'intro': intro,
      'region': region,
      'maxMembers': maxMembers,
      'applications': <LeagueRow>[],
      'createdAt': iso(day(-30, 12)),
      'demo': demo,
      'example': true,
    };
  }

  final teams = [
    team(
      'hoopers',
      'CAU Hoopers',
      'basketball',
      'Dongjak-gu, Seoul',
      'Campus pickup crew. Weekday evenings, all levels welcome.',
      7,
      12,
    ),
    team(
      'nightballers',
      'Han River Night Ballers',
      'basketball',
      'Yeongdeungpo-gu, Seoul',
      'Outdoor 5v5 under the lights every Friday night.',
      9,
      15,
    ),
    team(
      'rookies',
      'Rookie 3x3 Club',
      'basketball',
      'Gwanak-gu, Seoul',
      'New to basketball? Learn the basics and play friendly 3x3.',
      3,
      8,
    ),
    team(
      'heukseok',
      'Heukseok FC',
      'soccer',
      'Dongjak-gu, Seoul',
      '11-a-side on Sunday mornings. Looking for a goalkeeper!',
      14,
      22,
    ),
    team(
      'futsal',
      'Sunday Futsal Crew',
      'soccer',
      'Seocho-gu, Seoul',
      'Indoor futsal with mixed levels and a friendly vibe.',
      7,
      12,
    ),
    team(
      'banpo',
      'Banpo United',
      'soccer',
      'Seocho-gu, Seoul',
      'Competitive futsal team. Training twice a week.',
      10,
      14,
    ),
  ];

  LeagueRow tournament({
    required String id,
    required String name,
    required String sport,
    required DateTime start,
    required int minutes,
    required String place,
    required String rules,
    required String requirements,
    required int participants,
    String status = 'open',
  }) => {
    'id': 'ex-cup-$id',
    'name': name,
    'sport': sport,
    'host': 'example-host-$id',
    'start': iso(start),
    'endDate': iso(start.add(Duration(minutes: minutes))),
    'endDateTimeVersion': 2,
    'minutes': minutes,
    'place': place,
    'rules': rules,
    'requirements': requirements,
    'status': status,
    'tournamentType': 'general',
    'certificationStatus': 'not_required',
    'certificationHistory': <LeagueRow>[],
    'demo': demo,
    'example': true,
    'participants': people('player-$id', participants),
  };

  final tournaments = [
    tournament(
      id: 'winter3x3',
      name: 'Winter 3x3 Challenge',
      sport: 'basketball',
      start: day(5, 14),
      minutes: 240,
      place: 'CAU Seoul Campus outdoor court',
      rules: '3x3 group stage + knockout. 10-minute games, first to 21.',
      requirements: 'Teams of 3–4 players. All levels welcome.',
      participants: 9,
    ),
    tournament(
      id: 'futsal',
      name: 'Seocho Futsal League',
      sport: 'soccer',
      start: day(9, 10),
      minutes: 300,
      place: 'Seocho Futsal Park',
      rules: '5v5 league. Two 15-minute halves per game.',
      requirements: 'Teams of 5–8 players. Indoor shoes required.',
      participants: 12,
    ),
    tournament(
      id: 'nightrun',
      name: 'Han River Night Run 5K',
      sport: 'running',
      start: day(7, 19, 30),
      minutes: 90,
      place: 'Yeouido Hangang Park',
      rules: '5K and 10K courses along the river. Self-timed with the app.',
      requirements: 'Anyone can join. Bring a light and water.',
      participants: 18,
    ),
    tournament(
      id: 'autumn',
      name: 'Autumn Campus Basketball Cup',
      sport: 'basketball',
      start: day(-20, 13),
      minutes: 300,
      place: 'CAU Seoul Campus gym',
      rules: 'Round robin, 2×10-minute halves.',
      requirements: 'Teams of 5–8 players.',
      participants: 16,
      status: 'finished',
    ),
  ];

  LeagueRow game(
    int n,
    String tournamentId,
    String home,
    String away,
    DateTime start, {
    int? homeScore,
    int? awayScore,
  }) => {
    'id': 'ex-game-$tournamentId-$n',
    'tournament': 'ex-cup-$tournamentId',
    'home': 'ex-team-$home',
    'away': 'ex-team-$away',
    'start': iso(start),
    'minutes': 40,
    'place': tournaments.firstWhere(
      (t) => t['id'] == 'ex-cup-$tournamentId',
    )['place'],
    'status': homeScore == null ? 'scheduled' : 'confirmed',
    'homeScore': ?homeScore,
    'awayScore': ?awayScore,
    'revision': 0,
    'history': [
      {'action': 'Example result', 'at': iso(start), 'by': 'Example'},
    ],
  };

  final games = [
    game(
      1,
      'autumn',
      'hoopers',
      'nightballers',
      day(-20, 13),
      homeScore: 42,
      awayScore: 38,
    ),
    game(
      2,
      'autumn',
      'nightballers',
      'rookies',
      day(-20, 14),
      homeScore: 35,
      awayScore: 21,
    ),
    game(
      3,
      'autumn',
      'rookies',
      'hoopers',
      day(-20, 15),
      homeScore: 24,
      awayScore: 40,
    ),
    game(1, 'winter3x3', 'hoopers', 'rookies', day(5, 14)),
    game(2, 'winter3x3', 'nightballers', 'hoopers', day(5, 15)),
    game(1, 'futsal', 'heukseok', 'futsal', day(9, 10)),
    game(2, 'futsal', 'banpo', 'heukseok', day(9, 11)),
  ];

  return {'teams': teams, 'tournaments': tournaments, 'games': games};
}
