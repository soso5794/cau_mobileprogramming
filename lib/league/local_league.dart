import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../members/member_store.dart';
import '../calendar/workout_event.dart';
import '../ranking/ranking_data.dart';
import '../running/running_record.dart';

typedef LeagueRow = Map<String, dynamic>;
List<LeagueRow> rows(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
List<String> ids(dynamic value) => List<String>.from(value as List? ?? []);
DateTime dateOf(LeagueRow r) => DateTime.parse(r['start'] as String).toLocal();

/// Device-only league data. Each mutation persists a complete snapshot before
/// publishing it; demos and login modes have separate workspaces.
class LocalLeague extends ChangeNotifier {
  LocalLeague({MemberStore? store}) : store = store ?? MemoryMemberStore();
  final MemberStore store;
  LeagueRow _root = {};
  String? actor, scope, error;
  bool operator = false,
      demo = false,
      busy = false,
      ready = false,
      _disposed = false;
  int _sequence = 0;
  LeagueRow get data => Map<String, dynamic>.from(_root[scope] as Map? ?? {});
  List<LeagueRow> list(String key) => rows(data[key]);
  String newId(String kind) =>
      '$kind-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void>? _restoring;
  Future<void> restore() {
    if (busy) return Future.value();
    return _restoring ??= _restore().whenComplete(() => _restoring = null);
  }

  Future<void> _restore() async {
    try {
      final raw = await store.read();
      if (raw != null) {
        final loaded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        _validateSnapshot(loaded);
        _root = loaded;
      }

      ready = true;
      error = null;
    } catch (_) {
      ready = false;
      error = '기기 대회 저장소를 읽지 못했어요. 원본을 보존했습니다. 다시 시도해주세요.';
    }
    _notify();
  }

  void _validateSnapshot(LeagueRow root) {
    for (final workspace in root.values) {
      final d = Map<String, dynamic>.from(workspace as Map);
      for (final key in ['teams', 'tournaments', 'games', 'meetings']) {
        final items = rows(d[key]);
        final seen = <String>{};
        for (final r in items) {
          require(
            r['id'] is String && seen.add(r['id'] as String),
            '저장된 ID가 유효하지 않습니다.',
          );
          if (key == 'teams') {
            require(
              r['name'] is String &&
                  r['captain'] is String &&
                  ['basketball', 'soccer'].contains(r['sport']),
              '팀 데이터 오류',
            );
            ids(r['members']);
          } else {
            dateOf(r);
            require(r['minutes'] is int && r['place'] is String, '일정 데이터 오류');
          }
          if (key == 'tournaments') {
            require(
              r['name'] is String &&
                  r['host'] is String &&
                  ['basketball', 'soccer', 'running'].contains(r['sport']) &&
                  ['open', 'finished', 'cancelled'].contains(r['status']),
              '대회 데이터 오류',
            );
            ids(r['participants']);
          }
          if (key == 'games') {
            require(
              r['revision'] is int &&
                  [
                    'scheduled',
                    'pending',
                    'confirmed',
                    'cancelled',
                  ].contains(r['status']),
              '경기 데이터 오류',
            );
            getRow(d, 'tournaments', r['tournament'] as String);
            getRow(d, 'teams', r['home'] as String);
            getRow(d, 'teams', r['away'] as String);
            if (r['status'] == 'confirmed' || r['status'] == 'pending') {
              require(
                r['homeScore'] is int && r['awayScore'] is int,
                '점수 데이터 오류',
              );
            }
            rows(r['history']);
          }
          if (key == 'meetings') {
            require(
              r['title'] is String &&
                  r['sport'] is String &&
                  r['sender'] is String &&
                  r['recipient'] is String &&
                  [
                    'pending',
                    'accepted',
                    'declined',
                    'cancelled',
                  ].contains(r['status']),
              '약속 데이터 오류',
            );
          }
        }
      }
    }
  }

  void bind(
    String? id, {
    required bool isOperator,
    required bool isDemo,
    required bool shared,
  }) {
    actor = id;
    operator = isOperator;
    demo = isDemo;
    scope = id == null
        ? null
        : isDemo
        ? 'demo:${shared ? 'server' : 'local'}:$id'
        : shared
        ? 'server-members'
        : 'local-members';
  }

  Future<bool> change(void Function(LeagueRow d) action) async {
    if (busy || actor == null) return false;
    final originalActor = actor, originalScope = scope;
    if (_restoring != null) await _restoring;
    if (!ready) await restore();
    if (!ready || busy || actor != originalActor || scope != originalScope) {
      return false;
    }
    busy = true;
    error = null;
    _notify();
    final key = scope;
    try {
      final root = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(_root)) as Map,
      );
      final d = Map<String, dynamic>.from(root[key] as Map? ?? {});
      action(d);
      root[key!] = d;
      await store.write(jsonEncode(root));
      _root = root;
      return true;
    } on FormatException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = '기기에 저장하지 못했어요. 변경을 적용하지 않았습니다.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  void require(bool value, String message) {
    if (!value) throw FormatException(message);
  }

  void put(LeagueRow d, String key, LeagueRow value) =>
      d[key] = [...rows(d[key]).where((r) => r['id'] != value['id']), value];
  LeagueRow getRow(LeagueRow d, String key, String id) =>
      rows(d[key]).firstWhere(
        (r) => r['id'] == id,
        orElse: () => throw const FormatException('항목이 없어졌어요. 다시 열어주세요.'),
      );
  bool canManage(LeagueRow tournament) =>
      operator || tournament['host'] == actor;
  Future<bool> createTeam(String name, RankingSport sport) => change((d) {
    require(
      sport != RankingSport.running &&
          name.trim().length >= 2 &&
          name.trim().length <= 30,
      '팀 이름은 2~30자, 종목은 농구·축구를 선택해주세요.',
    );
    require(
      !rows(
        d['teams'],
      ).any((t) => t['name'] == name.trim() && t['sport'] == sport.name),
      '같은 종목에 같은 팀 이름이 있어요.',
    );
    put(d, 'teams', {
      'id': newId('team'),
      'name': name.trim(),
      'sport': sport.name,
      'captain': actor,
      'members': [actor],
      'demo': demo,
    });
  });
  Future<bool> joinTeam(String id, bool join) => change((d) {
    final t = getRow(d, 'teams', id);
    final members = ids(t['members']);
    require(t['captain'] != actor || join, '팀장은 팀에서 탈퇴할 수 없어요.');
    put(d, 'teams', {
      ...t,
      'members': join
          ? {...members, actor!}.toList()
          : members.where((v) => v != actor).toList(),
    });
  });
  Future<bool> saveTournament(LeagueRow value) => change((d) {
    final existing = rows(
      d['tournaments'],
    ).where((t) => t['id'] == value['id']).firstOrNull;
    require(existing == null || canManage(existing), '주최자 또는 운영자만 변경할 수 있어요.');
    require(
      (value['name'] as String).trim().length >= 2 &&
          (value['name'] as String).length <= 60,
      '대회 이름은 2~60자로 입력해주세요.',
    );
    require(
      ['basketball', 'soccer', 'running'].contains(value['sport']),
      '종목을 확인해주세요.',
    );
    require(
      (value['place'] as String).trim().isNotEmpty &&
          (value['place'] as String).length <= 100,
      '장소는 1~100자로 입력해주세요.',
    );
    require(
      (value['rules'] as String).length <= 500 &&
          (value['requirements'] as String).length <= 500,
      '방식·참가 조건은 각각 500자 이내로 입력해주세요.',
    );
    final start = dateOf(value);
    final minutes = value['minutes'] as int;
    require(
      start.year >= 2000 &&
          start.year <= 2100 &&
          minutes >= 10 &&
          minutes <= 720,
      '날짜와 10~720분의 시간을 확인해주세요.',
    );
    require(
      existing == null || existing['sport'] == value['sport'],
      '생성한 대회의 종목은 변경할 수 없어요.',
    );
    put(d, 'tournaments', {
      ...value,
      'host': existing?['host'] ?? actor,
      'demo': existing?['demo'] ?? demo,
      'status': existing?['status'] ?? 'open',
      'participants': existing?['participants'] ?? <String>[],
    });
  });
  Future<bool> tournamentStatus(String id, String status) => change((d) {
    final t = getRow(d, 'tournaments', id);
    require(canManage(t), '주최자 또는 운영자만 변경할 수 있어요.');
    require(['open', 'finished', 'cancelled'].contains(status), '상태를 확인해주세요.');
    if (status == 'finished') {
      require(
        rows(d['games'])
            .where((g) => g['tournament'] == id && g['status'] != 'cancelled')
            .every((g) => g['status'] == 'confirmed'),
        '미확정 경기 결과를 먼저 처리해주세요.',
      );
    }
    put(d, 'tournaments', {...t, 'status': status});
  });
  Future<bool> participate(String id, bool join) => change((d) {
    final t = getRow(d, 'tournaments', id);
    require(t['status'] == 'open', '참가 변경은 진행 중인 대회에서만 가능해요.');
    final participants = ids(t['participants']);
    put(d, 'tournaments', {
      ...t,
      'participants': join
          ? {...participants, actor!}.toList()
          : participants.where((v) => v != actor).toList(),
    });
  });
  Future<bool> saveGame(LeagueRow value) => change((d) {
    final t = getRow(d, 'tournaments', (value['tournament'] as String));
    require(
      canManage(t) && t['status'] == 'open',
      '진행 중인 대회의 주최자 또는 운영자만 경기 일정을 관리할 수 있어요.',
    );
    final home = getRow(d, 'teams', (value['home'] as String)),
        away = getRow(d, 'teams', (value['away'] as String));
    require(
      home['id'] != away['id'] &&
          home['sport'] == t['sport'] &&
          away['sport'] == t['sport'],
      '서로 다른 같은 종목의 팀을 선택해주세요.',
    );
    final old = rows(
      d['games'],
    ).where((g) => g['id'] == value['id']).firstOrNull;
    require(old == null || old['tournament'] == t['id'], '대회를 변경할 수 없어요.');
    require(
      old == null || old['status'] == 'scheduled',
      '결과 입력 전 경기만 일정을 수정할 수 있어요.',
    );
    require(
      dateOf(value).year >= 2000 &&
          dateOf(value).year <= 2100 &&
          (value['minutes'] as int) >= 10 &&
          (value['minutes'] as int) <= 720,
      '경기 시간은 10~720분으로 입력해주세요.',
    );
    require(
      (value['place'] as String).trim().isNotEmpty &&
          (value['place'] as String).length <= 100,
      '경기 장소를 확인해주세요.',
    );
    put(d, 'games', {
      ...value,
      'status': 'scheduled',
      'revision': old?['revision'] ?? 0,
      'history': old?['history'] ?? <LeagueRow>[],
    });
  });
  Future<bool> submitScore(
    String id,
    int revision,
    int homeScore,
    int awayScore,
  ) => change((d) {
    final g = getRow(d, 'games', id),
        t = getRow(d, 'tournaments', (g['tournament'] as String));
    final h = getRow(d, 'teams', (g['home'] as String)),
        a = getRow(d, 'teams', (g['away'] as String));
    require(
      t['status'] == 'open' && g['status'] != 'cancelled',
      '종료·취소된 경기는 입력할 수 없어요.',
    );
    require(
      operator || h['captain'] == actor || a['captain'] == actor,
      '해당 팀장 또는 운영자만 결과를 입력할 수 있어요.',
    );
    require(g['revision'] == revision, '결과가 바뀌었어요. 최신 경기에서 다시 입력해주세요.');
    require(
      homeScore >= 0 &&
          awayScore >= 0 &&
          homeScore <= 9999 &&
          awayScore <= 9999,
      '점수는 0~9999로 입력해주세요.',
    );
    require(
      t['sport'] != 'basketball' || homeScore != awayScore,
      '농구는 연장전까지 포함한 최종 승패를 입력해주세요.',
    );
    require(!dateOf(g).isAfter(DateTime.now()), '경기 시작 전에는 결과를 입력할 수 없어요.');
    put(d, 'games', {
      ...g,
      'homeScore': homeScore,
      'awayScore': awayScore,
      'status': 'pending',
      'submittedBy': actor,
      'revision': revision + 1,
      'history': [
        ...rows(g['history']),
        {
          'action': '결과 제출',
          'by': actor,
          'at': DateTime.now().toIso8601String(),
          'score': '$homeScore:$awayScore',
        },
      ],
    });
  });
  Future<bool> confirmScore(
    String id,
    int revision, {
    bool simulation = false,
  }) => change((d) {
    final g = getRow(d, 'games', id),
        t = getRow(d, 'tournaments', (g['tournament'] as String));
    require(operator || (demo && simulation), '경기 결과 확정은 운영자가 합니다.');
    require(
      t['status'] == 'open' &&
          g['status'] == 'pending' &&
          g['revision'] == revision,
      '최신 확인 대기 결과만 확정할 수 있어요.',
    );
    put(d, 'games', {
      ...g,
      'status': 'confirmed',
      'revision': revision + 1,
      'history': [
        ...rows(g['history']),
        {
          'action': simulation ? 'DEMO 가상 운영자 확정' : '운영자 확정',
          'by': actor,
          'at': DateTime.now().toIso8601String(),
        },
      ],
    });
  });
  Future<bool> cancelGame(String id) => change((d) {
    final g = getRow(d, 'games', id),
        t = getRow(d, 'tournaments', (g['tournament'] as String));
    require(
      canManage(t) && t['status'] == 'open',
      '진행 중인 대회 주최자 또는 운영자만 취소할 수 있어요.',
    );
    put(d, 'games', {
      ...g,
      'status': 'cancelled',
      'revision': (g['revision'] as int) + 1,
      'history': [
        ...rows(g['history']),
        {
          'action': '경기 취소',
          'by': actor,
          'at': DateTime.now().toIso8601String(),
        },
      ],
    });
  });
  List<SportRankingEntry> standings({String? tournament}) {
    final teams = list('teams'), tournaments = list('tournaments');
    final games = list('games').where(
      (g) =>
          g['status'] == 'confirmed' &&
          (tournament == null || g['tournament'] == tournament) &&
          tournaments.any(
            (t) => t['id'] == g['tournament'] && t['status'] != 'cancelled',
          ),
    );
    return [
      for (final team in teams.where(
        (t) =>
            tournament == null ||
            games.any((g) => g['home'] == t['id'] || g['away'] == t['id']),
      ))
        _standing(team, games),
    ];
  }

  SportRankingEntry _standing(LeagueRow team, Iterable<LeagueRow> games) {
    int wins = 0, draws = 0, losses = 0, gf = 0, ga = 0;
    for (final g in games.where(
      (g) => g['home'] == team['id'] || g['away'] == team['id'],
    )) {
      final home = g['home'] == team['id'];
      final a = (g[home ? 'homeScore' : 'awayScore'] as int),
          b = (g[home ? 'awayScore' : 'homeScore'] as int);
      gf += a;
      ga += b;
      if (a > b) {
        wins++;
      } else if (a == b) {
        draws++;
      } else {
        losses++;
      }
    }
    return SportRankingEntry(
      id: (team['id'] as String),
      name: (team['name'] as String),
      sport: RankingSport.values.byName((team['sport'] as String)),
      memberIds: ids(team['members']),
      ownerId: (team['captain'] as String?),
      wins: wins,
      draws: draws,
      losses: losses,
      goalsFor: gf,
      goalsAgainst: ga,
      isDemo: team['demo'] == true,
    );
  }

  Future<bool> remember(String kind, String id, String title) => change((d) {
    final key = 'recent:$actor';
    d[key] = [
      {'id': '$kind:$id', 'kind': kind, 'target': id, 'name': title},
      ...rows(d[key]).where((r) => r['id'] != '$kind:$id'),
    ].take(30).toList();
  });
  Future<bool> invite(LeagueRow value) => change((d) {
    require(
      !rows(d['meetings']).any((m) => m['id'] == value['id']),
      '이미 저장한 제안이에요.',
    );
    require(
      value['recipient'] != actor && (value['recipient'] as String).isNotEmpty,
      '다른 회원에게 제안해주세요.',
    );
    final event = WorkoutEvent(
      id: (value['id'] as String),
      title: (value['title'] as String),
      sport: (value['sport'] as String),
      start: dateOf(value),
      minutes: (value['minutes'] as int),
      place: (value['place'] as String),
    );
    require(event.validate() == null, event.validate() ?? '');
    require(event.start.isAfter(DateTime.now()), '미래 일정을 선택해주세요.');
    put(d, 'meetings', {...value, 'sender': actor, 'status': 'pending'});
  });
  Future<bool> respond(String id, String status, {bool simulation = false}) =>
      change((d) {
        final m = getRow(d, 'meetings', id);
        require(
          ['accepted', 'declined', 'cancelled'].contains(status),
          '상태를 확인해주세요.',
        );
        require(
          status == 'cancelled'
              ? (m['sender'] == actor || m['recipient'] == actor)
              : (m['recipient'] == actor ||
                    (demo && simulation && m['sender'] == actor)),
          '상대방이 직접 응답해야 해요.',
        );
        require(
          status == 'cancelled'
              ? ['pending', 'accepted'].contains(m['status'])
              : m['status'] == 'pending',
          '이미 처리된 약속이에요.',
        );
        put(d, 'meetings', {
          ...m,
          'status': status,
          'simulatedResponse': simulation && demo,
        });
      });
  Future<bool> complete(String id, bool value) => change((d) {
    d['done:$actor:$id'] = value;
  });
  List<WorkoutEvent> events() {
    if (actor == null) return [];
    final d = data;
    final all = <WorkoutEvent>[];
    void add(
      String id,
      String title,
      String sport,
      LeagueRow row, {
      bool completed = false,
      String notes = '',
    }) {
      all.add(
        WorkoutEvent(
          id: 'league-$id',
          title: title,
          sport: sport,
          start: dateOf(row),
          minutes: row['minutes'] as int,
          place: row['place'] as String? ?? '',
          notes: notes,
          completed: completed || d['done:$actor:league-$id'] == true,
        ),
      );
    }

    for (final t in list('tournaments').where(
      (t) =>
          t['status'] != 'cancelled' && ids(t['participants']).contains(actor),
    )) {
      add(
        't-${t['id']}',
        (t['name'] as String),
        RankingSport.values.byName((t['sport'] as String)).label,
        t,
        notes: '대회 참가 일정${t['demo'] == true ? ' · 가상 대회' : ''}',
      );
    }
    for (final g in list('games').where((g) => g['status'] != 'cancelled')) {
      final t = list('tournaments')
          .where(
            (t) => t['id'] == g['tournament'] && t['status'] != 'cancelled',
          )
          .firstOrNull;
      final h = list('teams').where((t) => t['id'] == g['home']).firstOrNull,
          a = list('teams').where((t) => t['id'] == g['away']).firstOrNull;
      if (t != null &&
          h != null &&
          a != null &&
          (ids(h['members']).contains(actor) ||
              ids(a['members']).contains(actor))) {
        add(
          'g-${g['id']}',
          '${h['name']} vs ${a['name']}',
          RankingSport.values.byName((t['sport'] as String)).label,
          g,
          completed: g['status'] == 'confirmed',
          notes:
              '${t['name']} · ${g['status'] == 'confirmed' ? '확정 결과 ${g['homeScore']}:${g['awayScore']}' : '경기 일정'}',
        );
      }
    }
    for (final m in list('meetings').where(
      (m) =>
          m['status'] == 'accepted' &&
          (m['sender'] == actor || m['recipient'] == actor),
    )) {
      add(
        'm-${m['id']}',
        (m['title'] as String),
        (m['sport'] as String),
        m,
        notes: m['simulatedResponse'] == true
            ? 'DEMO 상대 수락 시뮬레이션'
            : '상호 수락한 운동 약속',
      );
    }
    return all;
  }

  Future<bool> seedDemo() => change((d) {
    require(demo, 'DEMO 계정에서만 가상 대회를 만들 수 있어요.');
    require(rows(d['tournaments']).isEmpty, '이미 대회가 있어요.');
    final now = DateTime.now();
    d['teams'] = [
      for (final s in ['basketball', 'soccer'])
        for (int n = 0; n < 2; n++)
          {
            'id': 'demo-$s-$n',
            'name':
                '${s == 'basketball' ? '코트' : '필드'} ${n == 0 ? '우리 팀' : '상대 팀'}',
            'sport': s,
            'captain': n == 0 ? actor : 'demo-opponent',
            'members': [n == 0 ? actor : 'demo-opponent'],
            'demo': true,
          },
    ];
    d['tournaments'] = [
      for (final s in ['basketball', 'soccer'])
        {
          'id': 'cup-$s',
          'name': '캠퍼스 ${s == 'basketball' ? '농구' : '축구'}컵',
          'sport': s,
          'host': actor,
          'start': now.subtract(const Duration(days: 7)).toIso8601String(),
          'minutes': 120,
          'place': '학교 운동장',
          'rules': '리그전 · 가상 대회',
          'requirements': '시연용',
          'status': s == 'soccer' ? 'finished' : 'open',
          'demo': true,
          'participants': <String>[],
        },
      {
        'id': 'upcoming',
        'name': '겨울 3대3 챌린지',
        'sport': 'basketball',
        'host': actor,
        'start': now.add(const Duration(days: 3)).toIso8601String(),
        'minutes': 120,
        'place': '학교 코트',
        'rules': '3대3 리그전',
        'requirements': '초보 환영 · 가상 대회',
        'status': 'open',
        'demo': true,
        'participants': <String>[],
      },
    ];
    d['games'] = [
      for (final s in ['basketball', 'soccer'])
        for (int n = 0; n < 6; n++)
          {
            'id': 'game-$s-$n',
            'tournament': 'cup-$s',
            'home': 'demo-$s-0',
            'away': 'demo-$s-1',
            'start': now.subtract(Duration(days: 7 - n)).toIso8601String(),
            'minutes': 60,
            'place': '학교 운동장',
            'status': n < 5 || s == 'soccer' ? 'confirmed' : 'scheduled',
            'homeScore': s == 'basketball' ? 40 + n : 2,
            'awayScore': s == 'basketball' ? 38 : 1,
            'revision': 0,
            'history': [
              {
                'action': '가상 대회 예시 결과',
                'at': now.toIso8601String(),
                'by': 'DEMO',
              },
            ],
          },
    ];
  });
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

List<WorkoutEvent> runningCalendar(List<RunningRecord> records) => [
  for (final r in records.where((r) => r.validSummary))
    WorkoutEvent(
      id: 'running-${r.id}',
      title: r.title,
      sport: '런닝',
      start: r.start.toLocal(),
      minutes: r.elapsed.inMinutes.clamp(1, 1440),
      completed: true,
      notes:
          '${(r.meters / 1000).toStringAsFixed(2)}km · ${r.durationLabel} · ${r.paceLabel} · ${r.origin}',
    ),
];
List<SportRankingEntry> runningStandings(
  List<RunningRecord> records,
  String owner,
  String name, {
  bool demo = false,
}) => [
  for (final r in records.where(
    (r) =>
        r.validSummary &&
        (demo || !r.isExample) &&
        r.elapsed.inSeconds > 0 &&
        !r.end.isAfter(DateTime.now()),
  ))
    for (final distance in RunningDistance.values)
      if ((r.meters - distance.kilometers * 1000).abs() <= 1)
        SportRankingEntry(
          id: 'running-${r.id}',
          sport: RankingSport.running,
          name: name,
          ownerId: owner,
          distance: distance,
          seconds: r.elapsed.inSeconds,
          achievedAt: r.end.toLocal(),
          registrationOrder: r.start.millisecondsSinceEpoch,
          isDemo: demo,
        ),
];
