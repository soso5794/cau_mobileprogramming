import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../ranking/ranking_data.dart';
import 'local_league.dart';

String when(LeagueRow r) {
  final d = dateOf(r);
  return '${d.year}/${d.month}/${d.day} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String statusLabel(dynamic status) =>
    {
      'open': '진행 중',
      'finished': '종료',
      'cancelled': '취소',
      'scheduled': '경기 예정',
      'pending': '확인 대기',
      'confirmed': '결과 확정',
      'accepted': '수락',
      'declined': '거절',
    }[status] ??
    '$status';
Future<void> openLeague(
  BuildContext context, {
  String kind = 'hub',
  String? id,
}) async {
  final league = context.read<AppState>().league;
  if (id != null) {
    final item = league
        .list(
          kind == 'team'
              ? 'teams'
              : kind == 'game'
              ? 'games'
              : 'tournaments',
        )
        .where((r) => r['id'] == id)
        .firstOrNull;
    if (item != null) {
      await league.remember(kind, id, (((item['name'] ?? '경기 상세') as String)));
    }
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LeagueScreen(kind: kind, id: id),
    ),
  );
}

void openRankingDetail(BuildContext context, SportRankingEntry entry) {
  final app = context.read<AppState>();
  if (app.league.list('teams').any((t) => t['id'] == entry.id)) {
    openLeague(context, kind: 'team', id: entry.id);
    return;
  }
  final record = app.runningRecords.records
      .where((r) => 'running-${r.id}' == entry.id)
      .firstOrNull;
  showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(entry.name),
      content: SingleChildScrollView(
        child: Text(
          '${entry.isDemo ? '시연 데이터\n' : ''}${entry.sport.label}\n${entry.detailLabel}\n${entry.valueLabel}\n${entry.sport == RankingSport.running ? '${entry.distance?.description} · 평균 페이스 ${entry.averagePaceLabel}\n' : ''}${record == null ? '기존 기기 성적 · 상세 경기 연결 없음' : '출처: ${record.origin}\n${record.dateLabel}\n${record.isExample ? '가상 러닝 기록' : '기기에서 가져온 러닝 기록'}'}',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('닫기')),
      ],
    ),
  );
}

class LeagueSection extends StatelessWidget {
  const LeagueSection({super.key, required this.sport});
  final RankingSport sport;
  @override
  Widget build(BuildContext context) {
    final l = context.watch<AppState>().league;
    final ts =
        l.list('tournaments').where((t) => t['sport'] == sport.name).toList()
          ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => openLeague(context),
              icon: const Icon(Icons.emoji_events_outlined),
              label: const Text('대회·팀 관리'),
            ),
            TextButton.icon(
              onPressed: () => openLeague(context, kind: 'recent'),
              icon: const Icon(Icons.history),
              label: const Text('최근 본 경기·대회'),
            ),
          ],
        ),
        if (l.error != null)
          Text(
            l.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (l.demo && ts.isEmpty)
          OutlinedButton(
            onPressed: l.busy ? null : l.seedDemo,
            child: const Text('가상 대회 시연 데이터 만들기'),
          ),
        const Text('최근 경기', style: TextStyle(fontWeight: FontWeight.bold)),
        for (final g
            in (l
                    .list('games')
                    .where((g) => ts.any((t) => t['id'] == g['tournament']))
                    .toList()
                  ..sort((a, b) => dateOf(b).compareTo(dateOf(a))))
                .take(3))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              [g['home'], g['away']]
                  .map(
                    (id) => l
                        .list('teams')
                        .firstWhere((t) => t['id'] == id)['name'],
                  )
                  .join(' vs '),
            ),
            subtitle: Text(
              '${when(g)} · ${statusLabel(g['status'])} · ${g['status'] == 'confirmed' ? '${g['homeScore']}:${g['awayScore']}' : '결과 미확정'}',
            ),
            onTap: () =>
                openLeague(context, kind: 'game', id: g['id'] as String),
          ),
        for (final section in ['다가오는 대회', '진행·지난 대회']) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              section,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final t in ts.where(
            (t) =>
                (dateOf(t).isAfter(DateTime.now())) == (section == '다가오는 대회'),
          ))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${t['name']}${t['demo'] == true ? ' · 가상 대회' : ''}'),
              subtitle: Text(
                '${when(t)} · ${t['place']} · ${statusLabel(t['status'])}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openLeague(
                context,
                kind: 'tournament',
                id: (t['id'] as String?),
              ),
            ),
        ],
        const Text(
          '이 기기에 저장 · 다른 PC/브라우저와 공유되지 않음',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}

class LeagueScreen extends StatelessWidget {
  const LeagueScreen({super.key, required this.kind, this.id});
  final String kind;
  final String? id;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>(), l = app.league;
    final children = <Widget>[];
    void heading(String s) => children.add(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(s, style: Theme.of(context).textTheme.titleLarge),
      ),
    );
    void text(String s) => children.add(Text(s));
    void action(String label, VoidCallback cb) => children.add(
      OutlinedButton(onPressed: l.busy ? null : cb, child: Text(label)),
    );
    void gameTile(LeagueRow g) {
      final teams = l.list('teams');
      String name(String id) =>
          (((teams.where((t) => t['id'] == id).firstOrNull?['name'] ?? id))
              as String);
      children.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            '${name((g['home'] as String))} vs ${name((g['away'] as String))}',
          ),
          subtitle: Text(
            '${when(g)} · ${statusLabel(g['status'])}${g['homeScore'] != null ? ' · ${g['homeScore']}:${g['awayScore']}' : ''}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              openLeague(context, kind: 'game', id: (g['id'] as String?)),
        ),
      );
    }

    if (l.actor == null) {
      text('로그인 후 이용해주세요.');
    } else if (kind == 'hub') {
      heading('기기 대회·팀 관리');
      text('랭킹·대회는 서버 모드에서도 이 기기에 저장됩니다. 팀장 제출 후 운영자가 결과를 확정합니다.');
      action('팀 만들기', () => editLeague(context, 'team'));
      action('대회 만들기', () => editLeague(context, 'tournament'));
      if (l.demo && l.list('tournaments').isEmpty) {
        action('가상 대회 시연 데이터 만들기', () => l.seedDemo());
      }
      heading('팀');
      for (final t in l.list('teams')) {
        children.add(
          ListTile(
            title: Text(
              '${t['name']} · ${RankingSport.values.byName((t['sport'] as String)).label}',
            ),
            subtitle: Text(
              '${ids(t['members']).length}명${t['captain'] == l.actor ? ' · 내가 팀장' : ''}',
            ),
            onTap: () =>
                openLeague(context, kind: 'team', id: (t['id'] as String?)),
          ),
        );
      }
      heading('대회');
      for (final t in l.list('tournaments')) {
        children.add(
          ListTile(
            title: Text('${t['name']}${t['demo'] == true ? ' · 가상 대회' : ''}'),
            subtitle: Text('${when(t)} · ${statusLabel(t['status'])}'),
            onTap: () => openLeague(
              context,
              kind: 'tournament',
              id: (t['id'] as String?),
            ),
          ),
        );
      }
    } else if (kind == 'tournament') {
      final t = l.list('tournaments').where((t) => t['id'] == id).firstOrNull;
      if (t == null) {
        text('대회를 찾을 수 없어요.');
      } else {
        heading((t['name'] as String));
        text(
          '${t['demo'] == true ? '가상 대회 · ' : ''}${statusLabel(t['status'])}\n${when(t)} · ${t['minutes']}분\n${t['place']}\n방식: ${t['rules']}\n참가 조건: ${t['requirements']}',
        );
        if (t['status'] == 'open') {
          action(
            ids(t['participants']).contains(l.actor)
                ? '개인 참가 취소'
                : '개인 참가 · 캘린더 등록',
            () => l.participate(id!, !ids(t['participants']).contains(l.actor)),
          );
        }
        if (l.canManage(t)) {
          action(
            '대회 정보 수정',
            () => editLeague(context, 'tournament', initial: t),
          );
          if (t['status'] == 'open') {
            if (t['sport'] != 'running') {
              action(
                '경기 일정 추가',
                () => editLeague(context, 'game', tournament: t),
              );
            }
            action(
              '대회 종료 · 최종 순위 확정',
              () => confirmAction(
                context,
                '모든 결과를 확인하고 대회를 종료할까요?',
                () => l.tournamentStatus(id!, 'finished'),
              ),
            );
            action(
              '대회 취소',
              () => confirmAction(
                context,
                '대회 일정과 해당 경기 성적이 집계에서 제외됩니다. 취소할까요?',
                () => l.tournamentStatus(id!, 'cancelled'),
              ),
            );
          }
        }
        heading(t['status'] == 'finished' ? '대회 최종 순위' : '대회 현재 순위');
        final ranked = l.standings(tournament: id);
        final sport = RankingSport.values.byName((t['sport'] as String));
        // Tournament standings include all teams with confirmed games; global basketball still requires 5.
        ranked.sort((a, b) => compareLeagueTeams(a, b));
        int place = 0;
        SportRankingEntry? previous;
        for (int i = 0; i < ranked.length; i++) {
          final e = ranked[i];
          if (previous == null || compareLeagueTeams(previous, e) != 0) {
            place = i + 1;
          }
          previous = e;
          children.add(
            ListTile(
              title: Text('$place위 · ${e.name}'),
              subtitle: Text('${e.detailLabel} · ${e.valueLabel}'),
              onTap: () => openLeague(context, kind: 'team', id: e.id),
            ),
          );
        }
        if (ranked.isEmpty) {
          text(
            sport == RankingSport.running
                ? '러닝 기록은 거리별 개인 랭킹에서 확인하세요.'
                : '확정된 경기 결과가 아직 없어요.',
          );
        }
        heading('대진·경기 이력');
        for (final g in l.list('games').where((g) => g['tournament'] == id)) {
          gameTile(g);
        }
      }
    } else if (kind == 'team') {
      final t = l.list('teams').where((t) => t['id'] == id).firstOrNull;
      if (t == null) {
        text('팀을 찾을 수 없어요.');
      } else {
        heading((t['name'] as String));
        text(
          '${RankingSport.values.byName((t['sport'] as String)).label} · ${ids(t['members']).length}명${t['captain'] == l.actor ? ' · 내가 팀장' : ''}',
        );
        final e = l.standings().firstWhere((e) => e.id == id);
        text(
          '${e.games}경기 · ${e.detailLabel}\n승률 ${e.winRate.toStringAsFixed(1)}%',
        );
        if (t['captain'] != l.actor) {
          action(
            ids(t['members']).contains(l.actor) ? '팀 탈퇴' : '팀 참가',
            () => l.joinTeam(id!, !ids(t['members']).contains(l.actor)),
          );
        }
        heading('경기 이력');
        for (final g
            in l
                .list('games')
                .where((g) => g['home'] == id || g['away'] == id)) {
          gameTile(g);
        }
        heading('대회 이력');
        for (final cup
            in l
                .list('tournaments')
                .where(
                  (t) => l
                      .list('games')
                      .any(
                        (g) =>
                            g['tournament'] == t['id'] &&
                            (g['home'] == id || g['away'] == id),
                      ),
                )) {
          children.add(
            ListTile(
              title: Text((cup['name'] as String)),
              subtitle: Text(statusLabel(cup['status'])),
              onTap: () => openLeague(
                context,
                kind: 'tournament',
                id: (cup['id'] as String?),
              ),
            ),
          );
        }
      }
    } else if (kind == 'game') {
      final g = l.list('games').where((g) => g['id'] == id).firstOrNull;
      if (g == null) {
        text('경기를 찾을 수 없어요.');
      } else {
        final t = l
            .list('tournaments')
            .firstWhere((t) => t['id'] == g['tournament']);
        final teams = l
            .list('teams')
            .where((t) => t['id'] == g['home'] || t['id'] == g['away'])
            .toList();
        heading(
          [g['home'], g['away']]
              .map((id) => teams.firstWhere((t) => t['id'] == id)['name'])
              .join(' vs '),
        );
        text(
          '${when(g)} · ${g['place']}\n${statusLabel(g['status'])}\n${g['homeScore'] ?? '-'} : ${g['awayScore'] ?? '-'}',
        );
        action(
          '대회 상세',
          () =>
              openLeague(context, kind: 'tournament', id: (t['id'] as String?)),
        );
        if (t['status'] == 'open' && g['status'] != 'cancelled') {
          if (l.operator || teams.any((t) => t['captain'] == l.actor)) {
            action(
              '경기 결과 입력·정정',
              () => editLeague(context, 'score', initial: g),
            );
          }
          if (g['status'] == 'pending' && (l.operator || l.demo)) {
            action(
              l.demo && !l.operator ? 'DEMO 가상 운영자 확정' : '결과 확정',
              () => l.confirmScore(
                id!,
                (g['revision'] as int),
                simulation: l.demo && !l.operator,
              ),
            );
          }
          if (l.canManage(t)) {
            if (g['status'] == 'scheduled') {
              action(
                '경기 시간·장소 수정',
                () => editLeague(context, 'game', initial: g, tournament: t),
              );
            }
            action(
              '경기 취소',
              () => confirmAction(
                context,
                '경기를 취소하고 연결 일정·집계에서 제외할까요?',
                () => l.cancelGame(id!),
              ),
            );
          }
        }
        heading('결과 변경 이력');
        for (final h in rows(g['history'])) {
          text(
            '${h['at']} · ${h['action']}${h['score'] != null ? ' · ${h['score']}' : ''}',
          );
        }
      }
    } else if (kind == 'recent') {
      heading('최근 본 경기·대회');
      for (final r in l.list('recent:${l.actor}')) {
        children.add(
          ListTile(
            title: Text((r['name'] as String)),
            subtitle: Text((r['kind'] as String)),
            onTap: () => openLeague(
              context,
              kind: (r['kind'] as String),
              id: (r['target'] as String?),
            ),
          ),
        );
      }
      if (children.length == 1) text('아직 열어본 항목이 없어요.');
    } else if (kind == 'activity') {
      heading('내 운동 이력');
      text('완료·참가 기록입니다. 최근 열람 이력과 별도로 표시합니다.');
      for (final e
          in app.calendarEvents.where((e) => e.completed).toList()
            ..sort((a, b) => b.start.compareTo(a.start))) {
        children.add(
          ListTile(
            title: Text(e.title),
            subtitle: Text('${e.start.toLocal()} · ${e.sport}\n${e.notes}'),
            onTap: e.id.startsWith('league-')
                ? () => openLinkedEvent(context, e.id)
                : null,
          ),
        );
      }
    } else if (kind == 'meetings') {
      heading('운동 약속');
      text('같은 기기 저장 공간의 회원끼리 제안·수락을 시연합니다. 다른 PC로 전송되지 않습니다.');
      for (final m
          in l
              .list('meetings')
              .where(
                (m) => m['sender'] == l.actor || m['recipient'] == l.actor,
              )) {
        heading((m['title'] as String));
        text('${when(m)} · ${m['place']} · ${statusLabel(m['status'])}');
        if (l.demo && m['status'] == 'pending' && m['sender'] == l.actor) {
          action(
            'DEMO 상대 수락 시뮬레이션',
            () => l.respond(m['id'] as String, 'accepted', simulation: true),
          );
        }
        if (m['status'] == 'pending' && m['recipient'] == l.actor) {
          action(
            '수락 · 캘린더 등록',
            () => l.respond((m['id'] as String), 'accepted'),
          );
          action('거절', () => l.respond((m['id'] as String), 'declined'));
        }
        if (['pending', 'accepted'].contains(m['status'])) {
          action(
            '약속 취소',
            () => confirmAction(
              context,
              '약속을 취소하고 연결 일정을 제거할까요?',
              () => l.respond((m['id'] as String), 'cancelled'),
            ),
          );
        }
      }
    }
    if (l.error != null) {
      children.add(
        Text(
          l.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          {
                'hub': '대회·팀',
                'tournament': '대회 상세',
                'team': '팀 상세',
                'game': '경기 상세',
                'recent': '최근 본 항목',
                'activity': '내 운동 이력',
                'meetings': '운동 약속',
              }[kind] ??
              '상세',
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: children,
          ),
        ),
      ),
    );
  }
}

int compareLeagueTeams(SportRankingEntry a, SportRankingEntry b) {
  if (a.sport == RankingSport.basketball) {
    final rate = b.winRate.compareTo(a.winRate);
    return rate != 0 ? rate : b.wins.compareTo(a.wins);
  }
  for (final pair in [
    (a.points, b.points),
    (a.goalDifference, b.goalDifference),
    (a.goalsFor, b.goalsFor),
    (a.wins, b.wins),
  ]) {
    final c = pair.$2.compareTo(pair.$1);
    if (c != 0) return c;
  }
  return 0;
}

Future<void> confirmAction(
  BuildContext context,
  String title,
  Future<bool> Function() action,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('돌아가기'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('확인'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) await action();
}

void openLinkedEvent(BuildContext context, String id) {
  if (id.startsWith('league-t-')) {
    openLeague(context, kind: 'tournament', id: id.substring(9));
  } else if (id.startsWith('league-g-')) {
    openLeague(context, kind: 'game', id: id.substring(9));
  } else {
    openLeague(context, kind: 'meetings');
  }
}

Future<void> editLeague(
  BuildContext context,
  String kind, {
  LeagueRow? initial,
  LeagueRow? tournament,
  String? recipient,
  String? sport,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _LeagueEditor(
    kind: kind,
    initial: initial,
    tournament: tournament,
    recipient: recipient,
    sport: sport,
  ),
);

class _LeagueEditor extends StatefulWidget {
  const _LeagueEditor({
    required this.kind,
    this.initial,
    this.tournament,
    this.recipient,
    this.sport,
  });
  final String kind;
  final LeagueRow? initial, tournament;
  final String? recipient, sport;
  @override
  State<_LeagueEditor> createState() => _LeagueEditorState();
}

class _LeagueEditorState extends State<_LeagueEditor> {
  final fields = <String, TextEditingController>{};
  late String sport, id;
  String? home, away, owner;
  late DateTime start;
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final l = context.read<AppState>().league;
    owner = l.actor;
    final r = widget.initial ?? {};
    id = (((r['id'] ?? l.newId(widget.kind))) as String);
    sport =
        (((r['sport'] ??
                widget.tournament?['sport'] ??
                widget.sport ??
                'basketball'))
            as String);
    start = r['start'] == null
        ? DateTime.now().add(const Duration(days: 1))
        : dateOf(r);
    home = (r['home'] as String?);
    away = (r['away'] as String?);
    for (final key in [
      'name',
      'place',
      'rules',
      'requirements',
      'minutes',
      'homeScore',
      'awayScore',
    ]) {
      final Object fallback =
          (((key == 'minutes'
                  ? 60
                  : key == 'place'
                  ? (widget.tournament?['place'] ?? '')
                  : '' as Object)
              as Object));
      fields[key] = TextEditingController(text: '${r[key] ?? fallback}');
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final l = context.read<AppState>().league;
    if (l.actor != owner) {
      setState(() => error = '계정이 바뀌었어요. 창을 닫고 다시 열어주세요.');
      return;
    }
    setState(() => saving = true);
    bool ok = false;
    final value = <String, dynamic>{
      'id': id,
      'name': fields['name']!.text.trim(),
      'sport': sport,
      'place': fields['place']!.text.trim(),
      'rules': fields['rules']!.text.trim(),
      'requirements': fields['requirements']!.text.trim(),
      'start': start.toIso8601String(),
      'minutes': int.tryParse(fields['minutes']!.text) ?? 0,
    };
    switch (widget.kind) {
      case 'team':
        ok = await l.createTeam(
          (value['name'] as String),
          RankingSport.values.byName(sport),
        );
      case 'tournament':
        ok = await l.saveTournament(value);
      case 'game':
        if (home != null && away != null) {
          ok = await l.saveGame({
            ...value,
            'tournament': widget.tournament!['id'],
            'home': home,
            'away': away,
          });
        }
      case 'score':
        ok = await l.submitScore(
          id,
          (widget.initial!['revision'] as int),
          int.tryParse(fields['homeScore']!.text) ?? -1,
          int.tryParse(fields['awayScore']!.text) ?? -1,
        );
      case 'meeting':
        ok = await l.invite({
          ...value,
          'title': value['name'],
          'sport': sport,
          'recipient': widget.recipient,
        });
    }
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        error = l.error ?? '필수 항목을 확인해주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<AppState>().league;
    if (l.actor != owner) {
      return AlertDialog(
        title: const Text('계정이 바뀌었어요'),
        content: const Text('창을 닫고 다시 열어주세요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
        ],
      );
    }
    Widget field(
      String key,
      String label, {
      bool number = false,
      int max = 100,
      int lines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: fields[key],
        key: Key('league-$key'),
        maxLength: max,
        maxLines: lines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return AlertDialog(
      title: Text(
        {
          'team': '팀 만들기',
          'tournament': '대회 정보',
          'game': '경기 일정',
          'score': '경기 결과',
          'meeting': '같이 운동 제안',
        }[widget.kind]!,
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (['team', 'tournament', 'meeting'].contains(widget.kind))
                field(
                  'name',
                  widget.kind == 'meeting' ? '약속 제목' : '이름',
                  max: widget.kind == 'team' ? 30 : 60,
                ),
              if (['team', 'tournament'].contains(widget.kind))
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sport,
                  decoration: const InputDecoration(labelText: '종목'),
                  items: [
                    for (final s in RankingSport.values.where(
                      (s) => widget.kind != 'team' || s != RankingSport.running,
                    ))
                      DropdownMenuItem(value: s.name, child: Text(s.label)),
                  ],
                  onChanged: widget.initial != null
                      ? null
                      : (s) => setState(() => sport = s!),
                ),
              if (widget.kind == 'game')
                for (final side in ['home', 'away'])
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: side == 'home' ? home : away,
                    decoration: InputDecoration(
                      labelText: side == 'home' ? '홈 팀' : '원정 팀',
                    ),
                    items: [
                      for (final t
                          in l.list('teams').where((t) => t['sport'] == sport))
                        DropdownMenuItem(
                          value: t['id'] as String,
                          child: Text((t['name'] as String)),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      if (side == 'home') {
                        home = v;
                      } else {
                        away = v;
                      }
                    }),
                  ),
              if (['tournament', 'game', 'meeting'].contains(widget.kind)) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: start,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100, 12, 31),
                          );
                          if (d == null || !context.mounted) return;
                          final t = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(start),
                          );
                          if (t != null && mounted) {
                            setState(
                              () => start = DateTime(
                                d.year,
                                d.month,
                                d.day,
                                t.hour,
                                t.minute,
                              ),
                            );
                          }
                        },
                  child: Text(
                    '일시: ${when({'start': start.toIso8601String()})}',
                  ),
                ),
                field('minutes', '운동 시간(분)', number: true, max: 4),
                field('place', '장소'),
              ],
              if (widget.kind == 'tournament') ...[
                field('rules', '대회 방식', max: 500, lines: 2),
                field('requirements', '참가 조건', max: 500, lines: 2),
              ],
              if (widget.kind == 'score') ...[
                const Text(
                  '팀장 제출 → 운영자 확정 후 반영. 정정 제출 시 기존 성적은 확정 전까지 집계에서 제외됩니다.',
                ),
                field('homeScore', '홈 점수', number: true, max: 4),
                field('awayScore', '원정 점수', number: true, max: 4),
              ],
              if (widget.kind == 'meeting')
                const Text(
                  '이 기기의 다른 계정에서 수락하면 양쪽 캘린더에 등록됩니다. 다른 PC로 전송되지 않습니다.',
                ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          key: const Key('league-save'),
          onPressed: saving || l.busy ? null : save,
          child: Text(saving ? '저장 중' : '저장'),
        ),
      ],
    );
  }
}
