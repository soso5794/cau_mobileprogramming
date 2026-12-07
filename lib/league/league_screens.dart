import 'package:exercise_assist/l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../models/sport_icons.dart';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import '../design/photo_cards.dart';
import '../design/app_bar_scroll_view.dart';
import '../ranking/ranking_data.dart';
import 'local_league.dart';

String when(LeagueRow r) => _dateTimeLabel(dateOf(r));

String _dateTimeLabel(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.year}/$month/$day $hour:$minute';
}

String tournamentPeriodLabel(LeagueRow tournament) {
  final start = dateOf(tournament);
  final rawEnd = tournament['endDate'] as String?;
  final end = rawEnd == null ? start : DateTime.parse(rawEnd).toLocal();
  return '${_dateTimeLabel(start)} ~ ${_dateTimeLabel(end)}';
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

String tournamentTypeLabel(LeagueRow tournament) =>
    (tournament['tournamentType'] as String? ?? 'general') == 'ranking'
    ? '랭킹전'
    : '일반 대회';

String certificationStatusLabel(LeagueRow tournament) {
  if ((tournament['tournamentType'] as String? ?? 'general') != 'ranking') {
    return '공식 랭킹 미반영';
  }
  if (tournament['demoCertification'] == true) {
    return 'DEMO 승인 · 시연용 랭킹 반영';
  }
  return switch (tournament['certificationStatus'] as String? ?? 'pending') {
    'pending' =>
      tournament['status'] == 'finished' ? '공인 심사 대기' : '대회 종료 후 공인 심사',
    'approved' => '공인 완료 · 랭킹 반영',
    'rejected' => '공인 거절 · 재심사 가능',
    _ => '공인 심사 대기',
  };
}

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
      title: AppText(entry.name),
      content: SingleChildScrollView(
        child: AppText(
          '${entry.isDemo ? '시연 데이터\n' : ''}${entry.sport.label}\n${entry.detailLabel}\n${entry.valueLabel}\n${entry.sport == RankingSport.running ? '${entry.distance?.description} · 평균 페이스 ${entry.averagePaceLabel}\n' : ''}${record == null ? '기존 기기 성적 · 상세 경기 연결 없음' : '출처: ${record.origin}\n${record.dateLabel}\n${record.isExample ? '가상 러닝 기록' : '기기에서 가져온 러닝 기록'}'}',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const AppText('닫기'),
        ),
      ],
    ),
  );
}

class TeamManagementPage extends StatefulWidget {
  const TeamManagementPage({super.key});

  @override
  State<TeamManagementPage> createState() => _TeamManagementPageState();
}

class _TeamManagementPageState extends State<TeamManagementPage> {
  int _tab = 0;

  String _applicationLabel(String status) => switch (status) {
    'pending' => '승인 대기',
    'approved' => '가입 승인',
    'rejected' => '가입 거절',
    'cancelled' => '신청 취소',
    _ => status,
  };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final league = app.league;
    final actor = league.actor;
    if (actor == null || app.members.profile == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('팀 관리')),
        body: const Center(child: AppText('로그인 후 팀 기능을 이용할 수 있어요.')),
      );
    }

    final myTeams =
        league
            .list('teams')
            .where((team) => ids(team['members']).contains(actor))
            .toList()
          ..sort(
            (a, b) => (a['name'] as String).compareTo(b['name'] as String),
          );
    final incoming = league.applicationsForActor(incoming: true);
    final sent = league.applicationsForActor();

    Widget empty(String message) => Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 42),
            const SizedBox(height: 10),
            AppText(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );

    Widget myTeamList() => myTeams.isEmpty
        ? empty('아직 소속된 팀이 없어요.\n팀 탭에서 팀을 만들거나 가입을 신청해보세요.')
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: myTeams.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final team = myTeams[index];
              final sport = RankingSport.values.byName(team['sport'] as String);
              final memberCount = ids(team['members']).length;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(
                      sport == RankingSport.basketball
                          ? Icons.sports_basketball
                          : Icons.sports_soccer,
                    ),
                  ),
                  title: AppText(team['name'] as String),
                  subtitle: AppText(
                    '${sport.label} · $memberCount/${team['maxMembers'] ?? 30}명${team['captain'] == actor ? ' · 팀장' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openLeague(
                    context,
                    kind: 'team',
                    id: team['id'] as String,
                  ),
                ),
              );
            },
          );

    Widget incomingList() => incoming.isEmpty
        ? empty('받은 가입 신청이 없어요.\n내가 팀장인 팀에 신청이 도착하면 여기에 표시돼요.')
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: incoming.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final application = incoming[index];
              final teamId = application['teamId'] as String;
              final applicationId = application['id'] as String;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        '${application['applicantName'] ?? '회원'} → ${application['teamName']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if ((application['message'] as String? ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: AppText(application['message'] as String),
                        ),
                      AppText(
                        '신청일 ${application['createdAt'] ?? '-'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.tonal(
                            onPressed: league.busy
                                ? null
                                : () => league.respondTeamApplication(
                                    teamId,
                                    applicationId,
                                    approve: true,
                                  ),
                            child: const AppText('승인'),
                          ),
                          OutlinedButton(
                            onPressed: league.busy
                                ? null
                                : () => league.respondTeamApplication(
                                    teamId,
                                    applicationId,
                                    approve: false,
                                  ),
                            child: const AppText('거절'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );

    Widget sentList() => sent.isEmpty
        ? empty('내가 보낸 가입 신청이 없어요.\n팀 탭에서 관심 있는 팀에 가입을 신청해보세요.')
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: sent.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final application = sent[index];
              final teamId = application['teamId'] as String;
              final status = application['status'] as String;
              final team = league
                  .list('teams')
                  .where((t) => t['id'] == teamId)
                  .firstOrNull;
              final canSimulate =
                  league.demo &&
                  team?['demo'] == true &&
                  team?['captain'] != actor &&
                  status == 'pending';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        application['teamName'] as String? ?? '팀',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      AppText(
                        '${RankingSport.values.byName(application['teamSport'] as String).label} · ${_applicationLabel(status)}',
                      ),
                      if (status == 'pending')
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: league.busy
                                  ? null
                                  : () => league.cancelTeamApplication(
                                      teamId,
                                      application['id'] as String,
                                    ),
                              child: const AppText('신청 취소'),
                            ),
                            if (canSimulate) ...[
                              OutlinedButton(
                                onPressed: league.busy
                                    ? null
                                    : () => league.simulateDemoTeamApplication(
                                        teamId,
                                        application['id'] as String,
                                        approve: true,
                                      ),
                                child: const AppText('DEMO 상대 승인'),
                              ),
                              OutlinedButton(
                                onPressed: league.busy
                                    ? null
                                    : () => league.simulateDemoTeamApplication(
                                        teamId,
                                        application['id'] as String,
                                        approve: false,
                                      ),
                                child: const AppText('DEMO 상대 거절'),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          );

    return Scaffold(
      appBar: AppBar(title: const AppText('팀 관리')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.groups_outlined, size: 18),
                  label: AppText('내 팀 (${myTeams.length})'),
                  selected: _tab == 0,
                  onSelected: (_) => setState(() => _tab = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.inbox_outlined, size: 18),
                  label: AppText('받은 신청 (${incoming.length})'),
                  selected: _tab == 1,
                  onSelected: (_) => setState(() => _tab = 1),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.send_outlined, size: 18),
                  label: AppText(
                    '내 신청 (${sent.where((a) => a['status'] == 'pending').length})',
                  ),
                  selected: _tab == 2,
                  onSelected: (_) => setState(() => _tab = 2),
                ),
              ],
            ),
          ),
          if (league.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: AppText(
                league.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [myTeamList(), incomingList(), sentList()],
            ),
          ),
        ],
      ),
    );
  }
}

class TeamManagementPanel extends StatefulWidget {
  const TeamManagementPanel({super.key});

  @override
  State<TeamManagementPanel> createState() => _TeamManagementPanelState();
}

class _TeamManagementPanelState extends State<TeamManagementPanel> {
  String _sportFilter = '전체';
  String _searchQuery = '';
  Future<void> _createTeam() => editLeague(context, 'team');

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final league = app.league;
    final profile = app.members.profile;
    final actor = league.actor;
    if (actor == null || profile == null) {
      return const Center(child: AppText('로그인 후 팀 기능을 이용할 수 있어요.'));
    }

    final allTeams = league.list('teams').toList()
      ..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    final discoverTeams = allTeams.where((team) {
      if (ids(team['members']).contains(actor) || team['captain'] == actor) {
        return false;
      }
      if (_sportFilter != '전체' &&
          RankingSport.values.byName(team['sport'] as String).label !=
              _sportFilter) {
        return false;
      }
      final query = _searchQuery.trim().toLowerCase();
      if (query.isEmpty) return true;
      return (team['name'] as String).toLowerCase().contains(query) ||
          (team['region'] as String? ?? '').toLowerCase().contains(query) ||
          (team['intro'] as String? ?? '').toLowerCase().contains(query);
    }).toList();
    Widget sectionTitle(String title, {String? subtitle, Widget? trailing}) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null)
                      AppText(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        );

    Widget teamCard(LeagueRow team) {
      final teamId = team['id'] as String;
      final memberIds = ids(team['members']);
      final mine = memberIds.contains(actor) || team['captain'] == actor;
      final status = league.teamApplicationStatus(teamId, actor);
      final maxMembers = team['maxMembers'] as int? ?? 30;
      final sport = RankingSport.values.byName(team['sport'] as String);
      return Card(
        key: ValueKey('team-card-$teamId'),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: SportPhoto(sport: sport.label, iconSize: 26),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          team['name'] as String,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        AppText(
                          '${sport.label} · ${team['region'] is String && (team['region'] as String).isNotEmpty ? team['region'] : '활동 지역 미설정'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (mine)
                    const Chip(label: AppText('내 팀'))
                  else if (status == 'pending')
                    const Chip(label: AppText('승인 대기')),
                ],
              ),
              if ((team['intro'] as String? ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                AppText(
                  team['intro'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 8),
              AppText(
                '${memberIds.length}/$maxMembers명 · 팀장 ${team['captain'] == actor ? '나' : '팀 운영자'}${team['demo'] == true ? ' · DEMO 예시' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          openLeague(context, kind: 'team', id: teamId),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const AppText('팀 상세'),
                    ),
                  ),
                  if (!mine) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: status == 'pending'
                          ? OutlinedButton(
                              onPressed: () =>
                                  openLeague(context, kind: 'team', id: teamId),
                              child: AppText(
                                league.demo && team['demo'] == true
                                    ? '상대 응답 보기'
                                    : '신청 관리',
                              ),
                            )
                          : FilledButton.icon(
                              onPressed:
                                  league.busy || memberIds.length >= maxMembers
                                  ? null
                                  : () => league.requestTeamJoin(
                                      teamId,
                                      applicantName: profile.nickname,
                                      message: '팀 활동에 참여하고 싶어요.',
                                    ),
                              icon: const Icon(
                                Icons.person_add_alt_1,
                                size: 18,
                              ),
                              label: const AppText('가입 신청'),
                            ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 850),
        child: AppBarScrollView(
          key: const PageStorageKey('ranking-team-panel'),
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // 팀 탭 맨 위: 사진 배너 + 흰 글씨 + 알약 버튼
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                image: sportBackdrop('농구', darken: 0.62),
                color: photoInk,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppText(
                      'TEAM',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      '운동 팀을 만들고 함께 성장해보세요',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const AppText(
                      '함께 운동할 팀원을 모으고 가입 신청을 관리해보세요.',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: league.busy ? null : _createTeam,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: photoInk,
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.add),
                          label: const AppText('팀 만들기'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('team-management-open'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const TeamManagementPage(),
                            ),
                          ),
                          icon: const Icon(Icons.manage_accounts_outlined),
                          label: const AppText('팀 관리'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (league.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AppText(
                  league.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            sectionTitle(
              '팀 찾기',
              subtitle: '가입하고 싶은 팀에 신청을 보내면 팀장이 승인 여부를 결정해요.',
              trailing: AppText('${discoverTeams.length}팀'),
            ),
            TextField(
              key: const Key('team-search'),
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: context.tr('팀 이름, 활동 지역, 소개로 검색'),
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final value in ['전체', '농구', '축구'])
                  ChoiceChip(
                    label: AppText(value),
                    selected: _sportFilter == value,
                    selectedColor: filterSelectionColor(value),
                    labelStyle:
                        _sportFilter == value &&
                            filterSelectionColor(value) != null
                        ? TextStyle(
                            color: sportSelectionForeground(
                              filterSelectionColor(value)!,
                            ),
                          )
                        : null,
                    checkmarkColor: filterSelectionColor(value) == null
                        ? null
                        : sportSelectionForeground(
                            filterSelectionColor(value)!,
                          ),
                    onSelected: (_) => setState(() => _sportFilter = value),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (discoverTeams.isEmpty)
              const _TeamEmptyCard(
                message: '조건에 맞는 팀이 없어요. 새 팀을 만들거나 종목 필터를 바꿔보세요.',
              ),
            for (final team in discoverTeams) teamCard(team),
            const SizedBox(height: 12),
            AppText(
              '팀 정보는 현재 기기 저장 공간에 보관됩니다.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class TournamentManagementPanel extends StatefulWidget {
  const TournamentManagementPanel({super.key});

  @override
  State<TournamentManagementPanel> createState() =>
      _TournamentManagementPanelState();
}

class _TournamentManagementPanelState extends State<TournamentManagementPanel> {
  String _tournamentStatusFilter = '전체';

  Future<void> _createTournament() => editLeague(context, 'tournament');

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final league = app.league;
    if (league.actor == null || app.members.profile == null) {
      return const Center(child: AppText('로그인 후 대회 기능을 이용할 수 있어요.'));
    }

    final tournaments = league.list('tournaments').toList()
      ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    final visibleTournaments = tournaments.where((tournament) {
      switch (_tournamentStatusFilter) {
        case '진행 중':
          return tournament['status'] == 'open';
        case '종료':
          return tournament['status'] == 'finished';
        case '취소':
          return tournament['status'] == 'cancelled';
        default:
          return true;
      }
    }).toList();

    final allGames = league
        .list('games')
        .where((game) => game['status'] != 'cancelled')
        .toList();
    final now = DateTime.now();
    final upcomingGames =
        allGames
            .where(
              (game) =>
                  game['status'] == 'scheduled' || game['status'] == 'pending',
            )
            .toList()
          ..sort((a, b) => dateOf(a).compareTo(dateOf(b)));
    final completedGames =
        allGames.where((game) => game['status'] == 'confirmed').toList()
          ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    final otherGames =
        allGames
            .where(
              (game) =>
                  game['status'] != 'scheduled' &&
                  game['status'] != 'pending' &&
                  game['status'] != 'confirmed',
            )
            .toList()
          ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    final scheduleGames = <LeagueRow>[
      ...upcomingGames.where((game) => !dateOf(game).isBefore(now)),
      ...upcomingGames.where((game) => dateOf(game).isBefore(now)),
      ...otherGames,
      ...completedGames,
    ];

    String teamNameFor(dynamic teamId, String fallback) {
      final row = league
          .list('teams')
          .where((team) => team['id'] == teamId)
          .firstOrNull;
      final name = row == null ? null : row['name'];
      return name is String ? name : fallback;
    }

    String tournamentNameFor(dynamic tournamentId) {
      final row = league
          .list('tournaments')
          .where((tournament) => tournament['id'] == tournamentId)
          .firstOrNull;
      final name = row == null ? null : row['name'];
      return name is String ? name : '대회';
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 850),
        child: AppBarScrollView(
          key: const PageStorageKey('ranking-tournament-panel'),
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // 대회 탭 맨 위: 축구장 사진 배너 + 흰 글씨
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                image: sportBackdrop('축구', darken: 0.6),
                color: photoInk,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          size: 28,
                          color: Color(0xFFFFD25A),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: AppText(
                            '대회와 경기 일정을 관리해보세요',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const AppText(
                      '새 대회를 만들고 참가 팀과 경기 결과를 한곳에서 관리할 수 있어요.',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const Key('tournament-create'),
                        onPressed: league.busy ? null : _createTournament,
                        icon: const Icon(Icons.add_rounded),
                        label: const AppText('대회 만들기'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const Key('tournament-recent'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: () => openLeague(context, kind: 'recent'),
                        icon: const Icon(Icons.history_rounded),
                        label: const AppText('최근 본 경기·대회'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (league.demo && tournaments.isEmpty && allGames.isEmpty)
              OutlinedButton.icon(
                onPressed: league.busy ? null : league.seedDemo,
                icon: const Icon(Icons.auto_awesome),
                label: const AppText('DEMO 팀·대회 예시 데이터 만들기'),
              ),
            if (league.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AppText(
                  league.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _LeagueHubMetric(
                    icon: Icons.emoji_events_rounded,
                    label: '등록 대회',
                    value:
                        '${tournaments.where((t) => t['status'] != 'cancelled').length}',
                    accent: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _LeagueHubMetric(
                    icon: Icons.sports_score_rounded,
                    label: '등록 경기',
                    value: '${allGames.length}',
                    accent: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const _LeagueHubSectionHeader(
              title: '대회 목록',
              subtitle: '대회 상태와 일정을 확인하고 상세 정보를 관리하세요.',
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in ['전체', '진행 중', '종료', '취소']) ...[
                    ChoiceChip(
                      label: AppText(filter),
                      selected: _tournamentStatusFilter == filter,
                      selectedColor: filterSelectionColor(filter),
                      color: WidgetStateProperty.resolveWith<Color?>((states) {
                        if (!states.contains(WidgetState.selected)) return null;
                        return filterSelectionColor(filter) ??
                            AppTheme.selectionLime;
                      }),
                      labelStyle:
                          _tournamentStatusFilter == filter &&
                              filterSelectionColor(filter) != null
                          ? TextStyle(
                              color: sportSelectionForeground(
                                filterSelectionColor(filter)!,
                              ),
                            )
                          : null,
                      checkmarkColor: filterSelectionColor(filter) == null
                          ? null
                          : sportSelectionForeground(
                              filterSelectionColor(filter)!,
                            ),
                      onSelected: (_) =>
                          setState(() => _tournamentStatusFilter = filter),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 7),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (visibleTournaments.isEmpty)
              _LeagueHubEmptyState(
                icon: Icons.emoji_events_outlined,
                title: tournaments.isEmpty ? '아직 등록된 대회가 없어요' : '해당하는 대회가 없어요',
                message: tournaments.isEmpty
                    ? '대회를 만들고 팀을 모아 첫 경기를 시작해보세요.'
                    : '다른 상태 필터를 선택해보세요.',
                actionLabel: tournaments.isEmpty ? '대회 만들기' : null,
                onAction: tournaments.isEmpty ? _createTournament : null,
              ),
            for (final tournament in visibleTournaments)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _LeagueTournamentHubCard(
                  tournament: tournament,
                  gameCount: allGames
                      .where((game) => game['tournament'] == tournament['id'])
                      .length,
                  onTap: () => openLeague(
                    context,
                    kind: 'tournament',
                    id: tournament['id'] as String,
                  ),
                ),
              ),
            _LeagueHubSectionHeader(
              title: '경기 일정',
              subtitle: '예정된 경기부터 완료된 경기까지 모두 확인할 수 있어요.',
              actionLabel: '전체 관리',
              onAction: () => openLeague(context, kind: 'hub'),
            ),
            if (scheduleGames.isEmpty)
              const _LeagueHubEmptyState(
                icon: Icons.sports_score_outlined,
                title: '등록된 경기가 아직 없어요',
                message: '대회 상세에서 경기 일정을 추가하면 이곳에 표시돼요.',
              ),
            for (final game in scheduleGames)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _LeagueGameHubCard(
                  game: game,
                  homeName: teamNameFor(game['home'], '홈 팀'),
                  awayName: teamNameFor(game['away'], '원정 팀'),
                  tournamentName: tournamentNameFor(game['tournament']),
                  onTap: () => openLeague(
                    context,
                    kind: 'game',
                    id: game['id'] as String,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            AppText(
              '대회·경기 정보는 현재 기기 저장 공간에 보관됩니다. 다른 기기와 자동 동기화되지는 않습니다.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LeagueHubSectionHeader extends StatelessWidget {
  const _LeagueHubSectionHeader({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            Icons.emoji_events_rounded,
            color: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              AppText(
                subtitle,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: AppText(actionLabel!)),
      ],
    );
  }
}

class _LeagueHubMetric extends StatelessWidget {
  const _LeagueHubMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withOpacity(.55)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 1),
                AppText(
                  value,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeagueHubTag extends StatelessWidget {
  const _LeagueHubTag(this.label, {this.tone = _LeagueHubTagTone.neutral});
  final String label;
  final _LeagueHubTagTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = switch (tone) {
      _LeagueHubTagTone.primary => colors.primaryContainer,
      _LeagueHubTagTone.success => Color.alphaBlend(
        Colors.green.withOpacity(.12),
        colors.surface,
      ),
      _LeagueHubTagTone.warning => Color.alphaBlend(
        Colors.orange.withOpacity(.14),
        colors.surface,
      ),
      _LeagueHubTagTone.error => colors.errorContainer,
      _LeagueHubTagTone.neutral => colors.surfaceContainerHighest,
    };
    final foreground = switch (tone) {
      _LeagueHubTagTone.primary => colors.onPrimaryContainer,
      _LeagueHubTagTone.success => Colors.green.shade800,
      _LeagueHubTagTone.warning => Colors.brown.shade800,
      _LeagueHubTagTone.error => colors.onErrorContainer,
      _LeagueHubTagTone.neutral => colors.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: AppText(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

enum _LeagueHubTagTone { neutral, primary, success, warning, error }

class _LeagueTournamentHubCard extends StatelessWidget {
  const _LeagueTournamentHubCard({
    required this.tournament,
    required this.gameCount,
    required this.onTap,
  });

  final LeagueRow tournament;
  final int gameCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sport = RankingSport.values.byName(tournament['sport'] as String);
    final isBasketball = sport == RankingSport.basketball;
    final status = tournament['status'] as String? ?? 'open';
    final statusTone = switch (status) {
      'finished' => _LeagueHubTagTone.neutral,
      'cancelled' => _LeagueHubTagTone.error,
      _ => _LeagueHubTagTone.success,
    };
    final ranking =
        (tournament['tournamentType'] as String? ?? 'general') == 'ranking';
    final certification = certificationStatusLabel(tournament);
    final certificationTone =
        tournament['demoCertification'] == true ||
            tournament['certificationStatus'] == 'approved'
        ? _LeagueHubTagTone.success
        : ranking
        ? _LeagueHubTagTone.warning
        : _LeagueHubTagTone.neutral;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withOpacity(.75)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 위쪽 종목 사진 띠 (사진 감성)
            SizedBox(
              height: 86,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SportPhoto(sport: sport.label),
                  const PhotoShade(strength: 0.55),
                  Positioned(
                    left: 14,
                    bottom: 10,
                    child: Icon(
                      isBasketball
                          ? Icons.sports_basketball_rounded
                          : sport == RankingSport.soccer
                          ? Icons.sports_soccer_rounded
                          : Icons.directions_run_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _LeagueHubTag(
                                  sport.label,
                                  tone: _LeagueHubTagTone.primary,
                                ),
                                _LeagueHubTag(
                                  tournamentTypeLabel(tournament),
                                  tone: ranking
                                      ? _LeagueHubTagTone.warning
                                      : _LeagueHubTagTone.neutral,
                                ),
                                if (tournament['demo'] == true)
                                  const _LeagueHubTag('DEMO'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            AppText(
                              tournament['name'] as String? ?? '이름 없는 대회',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Container(
                    height: 1,
                    color: colors.outlineVariant.withOpacity(.65),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 17,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: AppText(
                          tournamentPeriodLabel(tournament),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 17,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: AppText(
                          tournament['place'] as String? ?? '장소 미정',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AppText(
                        '$gameCount경기',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.primary,
                            ),
                      ),
                    ],
                  ),
                  if (ranking) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _LeagueHubTag(
                          status == 'finished'
                              ? '대회 종료'
                              : status == 'cancelled'
                              ? '취소됨'
                              : '진행 중',
                          tone: statusTone,
                        ),
                        _LeagueHubTag(certification, tone: certificationTone),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    _LeagueHubTag(
                      status == 'finished'
                          ? '대회 종료'
                          : status == 'cancelled'
                          ? '취소됨'
                          : '진행 중',
                      tone: statusTone,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeagueGameHubCard extends StatelessWidget {
  const _LeagueGameHubCard({
    required this.game,
    required this.homeName,
    required this.awayName,
    required this.tournamentName,
    required this.onTap,
  });

  final LeagueRow game;
  final String homeName;
  final String awayName;
  final String tournamentName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = game['status'] as String? ?? 'scheduled';
    final confirmed = status == 'confirmed';
    final tone = confirmed
        ? _LeagueHubTagTone.success
        : status == 'pending'
        ? _LeagueHubTagTone.warning
        : _LeagueHubTagTone.primary;
    final score = confirmed
        ? '${game['homeScore'] ?? 0} : ${game['awayScore'] ?? 0}'
        : 'VS';

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withOpacity(.6)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      tournamentName,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _LeagueHubTag(statusLabel(status), tone: tone),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      homeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: AppText(
                      score,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: AppText(
                      awayName,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: AppText(
                      when(game),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: AppText(
                      game['place'] as String? ?? '장소 미정',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeagueHubEmptyState extends StatelessWidget {
  const _LeagueHubEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withOpacity(.65)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 27, color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          AppText(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          AppText(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 11),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: AppText(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _TeamEmptyCard extends StatelessWidget {
  const _TeamEmptyCard({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: AppText(message, textAlign: TextAlign.center),
    ),
  );
}

class _TournamentHero extends StatelessWidget {
  const _TournamentHero({
    required this.name,
    required this.sport,
    required this.type,
    required this.status,
    required this.date,
    required this.isDemo,
    required this.isRanking,
  });

  final String name;
  final String sport;
  final String type;
  final String status;
  final String date;
  final bool isDemo;
  final bool isRanking;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        image: sportBackdrop(sport),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, Colors.black, .22)!,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withAlpha(48),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroTag(text: status),
              _HeroTag(text: type),
              if (isDemo) const _HeroTag(text: 'DEMO'),
              if (isRanking) const _HeroTag(text: '랭킹전'),
            ],
          ),
          const SizedBox(height: 18),
          AppText(
            name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          AppText(
            '$sport 대회',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white.withAlpha(220),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),
          Divider(color: Colors.white.withAlpha(55), height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 18,
                color: Colors.white.withAlpha(230),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppText(
                  date,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withAlpha(235),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withAlpha(34),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withAlpha(60)),
    ),
    child: AppText(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _MatchHero extends StatelessWidget {
  const _MatchHero({
    required this.homeName,
    required this.awayName,
    required this.homeScore,
    required this.awayScore,
    required this.status,
    required this.tournamentName,
    required this.isCancelled,
    required this.isConfirmed,
    this.sport = '',
  });

  /// 배경 사진용 종목 이름 (예: '농구')
  final String sport;
  final String homeName;
  final String awayName;
  final int? homeScore;
  final int? awayScore;
  final String status;
  final String tournamentName;
  final bool isCancelled;
  final bool isConfirmed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scoreStyle = Theme.of(context).textTheme.headlineMedium?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
      decoration: BoxDecoration(
        image: sportBackdrop(sport, darken: 0.6),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, Colors.black, .22)!,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withAlpha(48),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _HeroTag(text: status),
              const SizedBox(width: 8),
              Flexible(
                child: AppText(
                  tournamentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: Colors.white.withAlpha(205),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _MatchTeamColumn(
                  name: homeName,
                  score: homeScore?.toString() ?? '–',
                  scoreStyle: scoreStyle,
                  icon: Icons.shield_outlined,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 35),
                child: AppText(
                  'VS',
                  style: TextStyle(
                    color: Colors.white.withAlpha(175),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              Expanded(
                child: _MatchTeamColumn(
                  name: awayName,
                  score: awayScore?.toString() ?? '–',
                  scoreStyle: scoreStyle,
                  icon: Icons.shield_outlined,
                ),
              ),
            ],
          ),
          if (isConfirmed) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(30),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, size: 15, color: Colors.white),
                  SizedBox(width: 6),
                  AppText(
                    '경기 결과 확정',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (isCancelled) ...[
            const SizedBox(height: 16),
            AppText(
              '취소된 경기입니다',
              style: TextStyle(
                color: Colors.white.withAlpha(220),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MatchTeamColumn extends StatelessWidget {
  const _MatchTeamColumn({
    required this.name,
    required this.score,
    required this.scoreStyle,
    required this.icon,
  });

  final String name;
  final String score;
  final TextStyle? scoreStyle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(32),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withAlpha(65)),
        ),
        child: Icon(icon, color: Colors.white, size: 25),
      ),
      const SizedBox(height: 9),
      AppText(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      ),
      const SizedBox(height: 7),
      AppText(score, style: scoreStyle),
    ],
  );
}

class _LeagueSectionCard extends StatelessWidget {
  const _LeagueSectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withAlpha(135)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 17, 17, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: scheme.primary, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _LeagueInfoRow extends StatelessWidget {
  const _LeagueInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: scheme.primary),
          ),
          const SizedBox(width: 11),
          SizedBox(
            width: 82,
            child: AppText(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppText(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeagueActionSection extends StatelessWidget {
  const _LeagueActionSection({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _LeagueSectionCard(
    title: title,
    icon: Icons.tune_rounded,
    child: Wrap(spacing: 9, runSpacing: 9, children: children),
  );
}

class _CertificationNotice extends StatelessWidget {
  const _CertificationNotice({
    required this.approved,
    required this.title,
    required this.message,
  });

  final bool approved;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = approved
        ? scheme.primaryContainer
        : scheme.tertiaryContainer;
    final foreground = approved
        ? scheme.onPrimaryContainer
        : scheme.onTertiaryContainer;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            approved ? Icons.verified_rounded : Icons.info_outline_rounded,
            color: foreground,
            size: 22,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                AppText(
                  message,
                  style: TextStyle(
                    color: foreground.withAlpha(225),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({
    required this.place,
    required this.name,
    required this.detail,
    required this.value,
    required this.onTap,
  });

  final int place;
  final String name;
  final String detail;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final medalColor = switch (place) {
      1 => const Color(0xFFD69A24),
      2 => const Color(0xFF8A969F),
      3 => const Color(0xFFB87952),
      _ => scheme.surfaceContainerHighest,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: medalColor,
                borderRadius: BorderRadius.circular(11),
              ),
              child: AppText(
                '$place',
                style: TextStyle(
                  color: place <= 3 ? Colors.white : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  AppText(
                    '$detail · $value',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _TournamentGameRow extends StatelessWidget {
  const _TournamentGameRow({
    required this.homeName,
    required this.awayName,
    required this.date,
    required this.status,
    required this.score,
    required this.onTap,
  });

  final String homeName;
  final String awayName;
  final String date;
  final String status;
  final String score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.sports, color: scheme.primary, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    '$homeName  vs  $awayName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    '$date · $status',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppText(
              score,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 3),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.date,
    required this.action,
    required this.score,
    required this.isLast,
  });

  final String date;
  final String action;
  final String? score;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String displayDate(String raw) {
      try {
        final value = DateTime.parse(raw).toLocal();
        return '${value.year}.${value.month.toString().padLeft(2, '0')}.${value.day.toString().padLeft(2, '0')} '
            '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
      } catch (_) {
        return raw;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 20,
          child: Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Container(width: 2, height: 43, color: scheme.outlineVariant),
            ],
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  action,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                AppText(
                  [
                    displayDate(date),
                    if (score != null && score!.isNotEmpty) '점수 $score',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LeagueInlineEmpty extends StatelessWidget {
  const _LeagueInlineEmpty({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 22),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Icon(icon, size: 27, color: scheme.onSurfaceVariant),
          const SizedBox(height: 8),
          AppText(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeagueEmptyNotice extends StatelessWidget {
  const _LeagueEmptyNotice({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 55),
      child: Column(
        children: [
          Icon(icon, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 14),
          AppText(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          AppText(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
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
        child: AppText(s, style: Theme.of(context).textTheme.titleLarge),
      ),
    );
    void text(String s) => children.add(AppText(s));
    void action(String label, VoidCallback cb) => children.add(
      OutlinedButton(onPressed: l.busy ? null : cb, child: AppText(label)),
    );
    void gameTile(LeagueRow g) {
      final teams = l.list('teams');
      final parentTournament = l
          .list('tournaments')
          .where((t) => t['id'] == g['tournament'])
          .firstOrNull;
      final isPendingRankResult =
          parentTournament?['tournamentType'] == 'ranking' &&
          g['status'] == 'pending';
      final gameStatusLabel = isPendingRankResult
          ? '결과 제출 · 최종 공인 대기'
          : statusLabel(g['status']);
      String name(String id) =>
          (((teams.where((t) => t['id'] == id).firstOrNull?['name'] ?? id))
              as String);
      children.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: AppText(
            '${name((g['home'] as String))} vs ${name((g['away'] as String))}',
          ),
          subtitle: AppText(
            '${when(g)} · $gameStatusLabel${g['homeScore'] != null ? ' · ${g['homeScore']}:${g['awayScore']}' : ''}',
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
      heading('대회·경기 관리');
      text('대회 일정, 참가 현황, 경기 기록을 확인하고 관리합니다. 팀 생성과 가입은 랭킹·팀의 팀 탭에서 이용할 수 있어요.');
      action('대회 만들기', () => editLeague(context, 'tournament'));
      if (l.demo && l.list('tournaments').isEmpty) {
        action('DEMO 팀·대회 예시 데이터 만들기', () => l.seedDemo());
      }
      if (l.operator) {
        heading('랭킹전 공인 심사 대기 · ${l.certificationQueue.length}건');
        if (l.certificationQueue.isEmpty) {
          text('공인 심사가 필요한 종료된 랭킹전이 없어요.');
        }
        for (final t in l.certificationQueue) {
          children.add(
            ListTile(
              leading: const Icon(Icons.verified_outlined),
              title: AppText(t['name'] as String),
              subtitle: AppText(
                '${tournamentTypeLabel(t)} · ${RankingSport.values.byName(t['sport'] as String).label} · ${certificationStatusLabel(t)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openLeague(
                context,
                kind: 'tournament',
                id: t['id'] as String,
              ),
            ),
          );
        }
      }
      heading('대회');
      for (final t in l.list('tournaments')) {
        children.add(
          ListTile(
            title: AppText(
              '${t['name']}${t['demo'] == true ? ' · 가상 대회' : ''}',
            ),
            subtitle: AppText(
              '${tournamentTypeLabel(t)} · ${tournamentPeriodLabel(t)} · ${statusLabel(t['status'])} · ${certificationStatusLabel(t)}',
            ),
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
        children.add(
          const _LeagueEmptyNotice(
            icon: Icons.emoji_events_outlined,
            title: '대회를 찾을 수 없어요',
            message: '삭제되었거나 더 이상 접근할 수 없는 대회입니다.',
          ),
        );
      } else {
        final isRankingTournament =
            (t['tournamentType'] as String? ?? 'general') == 'ranking';
        final certificationStatus =
            t['certificationStatus'] as String? ??
            (isRankingTournament ? 'pending' : 'not_required');
        final sport = RankingSport.values.byName(t['sport'] as String);
        final participants = ids(t['participants']);
        final tournamentGames =
            l.list('games').where((g) => g['tournament'] == id).toList()
              ..sort((a, b) => dateOf(a).compareTo(dateOf(b)));

        children.add(
          _TournamentHero(
            name: t['name'] as String,
            sport: sport.label,
            type: tournamentTypeLabel(t),
            status: statusLabel(t['status']),
            date: when(t),
            isDemo: t['demo'] == true,
            isRanking: isRankingTournament,
          ),
        );
        children.add(const SizedBox(height: 16));
        children.add(
          _LeagueSectionCard(
            title: '대회 정보',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                _LeagueInfoRow(
                  icon: Icons.calendar_month_outlined,
                  label: '대회 기간',
                  value: tournamentPeriodLabel(t),
                ),
                _LeagueInfoRow(
                  icon: Icons.schedule_rounded,
                  label: '시작 일시',
                  value: when(t),
                ),
                _LeagueInfoRow(
                  icon: Icons.place_outlined,
                  label: '장소',
                  value: (t['place'] as String? ?? '').isEmpty
                      ? '장소 미정'
                      : t['place'] as String,
                ),
                _LeagueInfoRow(
                  icon: sport == RankingSport.basketball
                      ? Icons.sports_basketball
                      : sport == RankingSport.soccer
                      ? Icons.sports_soccer
                      : Icons.directions_run_outlined,
                  label: '종목 · 유형',
                  value: '${sport.label} · ${tournamentTypeLabel(t)}',
                ),
                _LeagueInfoRow(
                  icon: Icons.account_tree_outlined,
                  label: '진행 방식',
                  value: (t['rules'] as String? ?? '').isEmpty
                      ? '별도 안내 없음'
                      : t['rules'] as String,
                ),
                _LeagueInfoRow(
                  icon: Icons.group_outlined,
                  label: '참가 조건',
                  value: (t['requirements'] as String? ?? '').isEmpty
                      ? '제한 없음'
                      : t['requirements'] as String,
                ),
                _LeagueInfoRow(
                  icon: Icons.people_alt_outlined,
                  label: '참가 인원',
                  value: '${participants.length}명',
                ),
                _LeagueInfoRow(
                  icon: Icons.verified_outlined,
                  label: '공인 상태',
                  value: certificationStatusLabel(t),
                  isLast: true,
                ),
              ],
            ),
          ),
        );
        children.add(const SizedBox(height: 14));

        final actionWidgets = <Widget>[];
        if (t['status'] == 'open') {
          final isParticipating = participants.contains(l.actor);
          actionWidgets.add(
            FilledButton.icon(
              onPressed: l.busy
                  ? null
                  : () => l.participate(id!, !isParticipating),
              icon: Icon(
                isParticipating ? Icons.event_busy : Icons.event_available,
              ),
              label: AppText(isParticipating ? '참가 취소' : '개인 참가 · 캘린더 등록'),
            ),
          );
        }
        if (l.canManage(t)) {
          actionWidgets.add(
            OutlinedButton.icon(
              onPressed: l.busy
                  ? null
                  : () => editLeague(context, 'tournament', initial: t),
              icon: const Icon(Icons.edit_outlined),
              label: const AppText('대회 정보 수정'),
            ),
          );
          if (isRankingTournament && t['status'] == 'finished') {
            actionWidgets.add(
              OutlinedButton.icon(
                onPressed: l.busy
                    ? null
                    : () => confirmAction(
                        context,
                        '대회를 다시 열면 기존 공인 랭킹은 무효화되고, 경기 결과를 수정한 뒤 다시 공인 심사를 받아야 합니다. 계속할까요?',
                        () => l.tournamentStatus(id!, 'open'),
                      ),
                icon: const Icon(Icons.lock_open_outlined),
                label: const AppText('대회 다시 열기'),
              ),
            );
          }
          if (t['status'] == 'open') {
            if (t['sport'] != 'running') {
              actionWidgets.add(
                OutlinedButton.icon(
                  onPressed: l.busy
                      ? null
                      : () => editLeague(context, 'game', tournament: t),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const AppText('경기 일정 추가'),
                ),
              );
            }
            actionWidgets.add(
              OutlinedButton.icon(
                onPressed: l.busy
                    ? null
                    : () => confirmAction(
                        context,
                        isRankingTournament
                            ? '모든 경기 결과가 제출되었는지 확인하고 대회를 종료할까요? 종료 후 운영자 한 명이 대회 전체 결과를 한 번에 공인 심사합니다.'
                            : '모든 경기 결과를 확인하고 대회를 종료할까요?',
                        () => l.tournamentStatus(id!, 'finished'),
                      ),
                icon: const Icon(Icons.flag_outlined),
                label: AppText(
                  isRankingTournament ? '종료 · 공인 심사 요청' : '대회 종료 · 순위 확정',
                ),
              ),
            );
            actionWidgets.add(
              OutlinedButton.icon(
                onPressed: l.busy
                    ? null
                    : () => confirmAction(
                        context,
                        '대회 일정과 해당 경기 성적이 집계에서 제외됩니다. 취소할까요?',
                        () => l.tournamentStatus(id!, 'cancelled'),
                      ),
                icon: const Icon(Icons.cancel_outlined),
                label: const AppText('대회 취소'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
              ),
            );
          }
        }
        if (l.operator &&
            !l.demo &&
            isRankingTournament &&
            t['status'] == 'finished' &&
            certificationStatus == 'pending') {
          actionWidgets.add(
            FilledButton.icon(
              onPressed: l.busy
                  ? null
                  : () => confirmAction(
                      context,
                      '최종 경기 결과를 확인했나요? 승인하면 이 대회의 확정 결과가 공식 랭킹 집계에 반영됩니다.',
                      () => l.reviewTournamentCertification(
                        id!,
                        approve: true,
                        note: '운영자 공인 심사 승인',
                      ),
                    ),
              icon: const Icon(Icons.verified_outlined),
              label: const AppText('공인 승인 · 공식 랭킹 반영'),
            ),
          );
          actionWidgets.add(
            OutlinedButton.icon(
              onPressed: l.busy
                  ? null
                  : () => confirmAction(
                      context,
                      '이 대회의 랭킹전 공인을 거절할까요? 공식 랭킹에는 반영되지 않습니다.',
                      () => l.reviewTournamentCertification(
                        id!,
                        approve: false,
                        note: '운영자 공인 심사 거절',
                      ),
                    ),
              icon: const Icon(Icons.gpp_bad_outlined),
              label: const AppText('공인 거절'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
            ),
          );
        }
        if (l.demo &&
            t['demo'] == true &&
            isRankingTournament &&
            t['status'] == 'finished' &&
            certificationStatus == 'pending') {
          actionWidgets.add(
            FilledButton.tonalIcon(
              onPressed: l.busy
                  ? null
                  : () => confirmAction(
                      context,
                      '시연용 공인 승인입니다. DEMO 데이터에만 승인 상태와 시연용 랭킹을 반영하며, 실제 공인 심사나 실제 회원의 랭킹에는 영향을 주지 않습니다. 진행할까요?',
                      () => l.demoApproveTournamentCertification(id!),
                    ),
              icon: const Icon(Icons.science_outlined),
              label: const AppText('공인 심사 DEMO 승인'),
            ),
          );
        }
        if (l.actor == t['host'] &&
            isRankingTournament &&
            t['status'] == 'finished' &&
            certificationStatus == 'rejected') {
          actionWidgets.add(
            FilledButton.icon(
              onPressed: l.busy
                  ? null
                  : () => l.requestTournamentRecertification(id!),
              icon: const Icon(Icons.refresh_rounded),
              label: const AppText('공인 재심사 요청'),
            ),
          );
        }
        if (actionWidgets.isNotEmpty) {
          children.add(
            _LeagueActionSection(title: '참가 및 운영', children: actionWidgets),
          );
          children.add(const SizedBox(height: 14));
        }

        if (isRankingTournament) {
          final approved = certificationStatus == 'approved';
          children.add(
            _CertificationNotice(
              approved: approved,
              title: certificationStatusLabel(t),
              message: approved
                  ? (t['demoCertification'] == true
                        ? 'DEMO 시연 데이터에 승인 상태를 적용했어요. 실제 공인 심사 및 실제 회원의 공식 랭킹에는 반영되지 않습니다.'
                        : '운영자 심사가 완료되어 공식 랭킹에 반영됩니다.')
                  : t['status'] == 'finished'
                  ? (t['demo'] == true
                        ? '시연용 DEMO 승인 버튼으로 공인 완료 화면과 시연용 랭킹을 확인할 수 있습니다.'
                        : '운영자 최종 승인 전까지 공식 랭킹에 반영되지 않습니다.')
                  : '팀장이 전체 경기 결과를 제출하고 주최자가 대회를 종료하면 운영자 1명이 최종 심사합니다.',
            ),
          );
          children.add(const SizedBox(height: 14));
        }

        final ranked = l.standings(tournament: id)
          ..sort((a, b) => compareLeagueTeams(a, b));
        final rankingRows = <Widget>[];
        int place = 0;
        SportRankingEntry? previous;
        for (int i = 0; i < ranked.length; i++) {
          final entry = ranked[i];
          if (previous == null || compareLeagueTeams(previous, entry) != 0) {
            place = i + 1;
          }
          previous = entry;
          rankingRows.add(
            _StandingRow(
              place: place,
              name: entry.name,
              detail: entry.detailLabel,
              value: entry.valueLabel,
              onTap: () => openLeague(context, kind: 'team', id: entry.id),
            ),
          );
        }
        children.add(
          _LeagueSectionCard(
            title: t['status'] == 'finished' ? '대회 최종 순위' : '대회 현재 순위',
            icon: Icons.leaderboard_outlined,
            trailing: AppText(
              '${ranked.length}팀',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: rankingRows.isEmpty
                ? _LeagueInlineEmpty(
                    icon: Icons.emoji_events_outlined,
                    message: sport == RankingSport.running
                        ? '러닝 기록은 거리별 개인 랭킹에서 확인하세요.'
                        : '확정된 경기 결과가 아직 없어요.',
                  )
                : Column(children: rankingRows),
          ),
        );
        children.add(const SizedBox(height: 14));

        final gameRows = <Widget>[];
        for (final game in tournamentGames) {
          final home = l
              .list('teams')
              .where((team) => team['id'] == game['home'])
              .firstOrNull;
          final away = l
              .list('teams')
              .where((team) => team['id'] == game['away'])
              .firstOrNull;
          if (gameRows.isNotEmpty) gameRows.add(const Divider(height: 1));
          gameRows.add(
            _TournamentGameRow(
              homeName: home?['name'] as String? ?? '홈 팀',
              awayName: away?['name'] as String? ?? '원정 팀',
              date: when(game),
              status: (isRankingTournament && game['status'] == 'pending')
                  ? '결과 제출 · 공인 대기'
                  : statusLabel(game['status']),
              score: game['homeScore'] == null
                  ? '예정'
                  : '${game['homeScore']} : ${game['awayScore']}',
              onTap: () =>
                  openLeague(context, kind: 'game', id: game['id'] as String),
            ),
          );
        }
        children.add(
          _LeagueSectionCard(
            title: '대진 · 경기 일정',
            icon: Icons.sports_score,
            trailing: AppText(
              '${tournamentGames.length}경기',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: gameRows.isEmpty
                ? const _LeagueInlineEmpty(
                    icon: Icons.calendar_today_outlined,
                    message: '아직 등록된 경기가 없어요. 경기 일정을 추가해보세요.',
                  )
                : Column(children: gameRows),
          ),
        );
      }
    } else if (kind == 'team') {
      final t = l.list('teams').where((t) => t['id'] == id).firstOrNull;
      if (t == null) {
        text('팀을 찾을 수 없어요.');
      } else {
        heading((t['name'] as String));
        final memberIds = ids(t['members']);
        final isCaptain = t['captain'] == l.actor;
        final isMember = memberIds.contains(l.actor);
        text(
          '${RankingSport.values.byName((t['sport'] as String)).label} · ${memberIds.length}/${t['maxMembers'] ?? 30}명${isCaptain
              ? ' · 내가 팀장'
              : isMember
              ? ' · 소속 팀'
              : ''}',
        );
        if ((t['region'] as String? ?? '').isNotEmpty)
          text('활동 지역 · ${t['region']}');
        if ((t['intro'] as String? ?? '').isNotEmpty)
          text(t['intro'] as String);
        final e = l.standings().where((e) => e.id == id).firstOrNull;
        text(
          e == null
              ? '아직 등록된 경기 기록이 없어요.'
              : '${e.games}경기 · ${e.detailLabel}\n승률 ${e.winRate.toStringAsFixed(1)}%',
        );
        if (!isCaptain && isMember) {
          action('팀 탈퇴', () => l.leaveTeam(id!));
        } else if (!isCaptain && !isMember) {
          final applicationStatus = l.teamApplicationStatus(id!, l.actor!);
          if (applicationStatus == 'pending') {
            final pending = rows(t['applications'])
                .where(
                  (a) => a['applicant'] == l.actor && a['status'] == 'pending',
                )
                .firstOrNull;
            action('가입 신청 취소', () {
              if (pending != null) {
                l.cancelTeamApplication(id!, pending['id'] as String);
              }
            });
            if (l.demo &&
                t['demo'] == true &&
                t['captain'] != l.actor &&
                pending != null) {
              action(
                'DEMO 상대 승인 시뮬레이션',
                () => l.simulateDemoTeamApplication(
                  id!,
                  pending['id'] as String,
                  approve: true,
                ),
              );
              action(
                'DEMO 상대 거절 시뮬레이션',
                () => l.simulateDemoTeamApplication(
                  id!,
                  pending['id'] as String,
                  approve: false,
                ),
              );
            }
          } else {
            action(
              applicationStatus == null ? '팀 가입 신청' : '다시 가입 신청',
              () => l.requestTeamJoin(
                id!,
                applicantName:
                    context.read<AppState>().members.profile?.nickname ?? '회원',
                message: '팀 활동에 참여하고 싶어요.',
              ),
            );
          }
        }
        if (isCaptain) {
          action('팀 정보 수정', () => editLeague(context, 'team', initial: t));
          final pendingApplications = rows(
            t['applications'],
          ).where((a) => a['status'] == 'pending').toList();
          heading('가입 신청 관리 · ${pendingApplications.length}건');
          if (pendingApplications.isEmpty) {
            text('새로운 가입 신청이 없어요.');
          }
          for (final application in pendingApplications) {
            children.add(
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppText(
                        application['applicantName'] as String? ?? '회원',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if ((application['message'] as String? ?? '').isNotEmpty)
                        AppText(application['message'] as String),
                      AppText(
                        '신청일 ${application['createdAt'] ?? '-'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.tonal(
                            onPressed: l.busy
                                ? null
                                : () => l.respondTeamApplication(
                                    id!,
                                    application['id'] as String,
                                    approve: true,
                                  ),
                            child: const AppText('승인'),
                          ),
                          OutlinedButton(
                            onPressed: l.busy
                                ? null
                                : () => l.respondTeamApplication(
                                    id!,
                                    application['id'] as String,
                                    approve: false,
                                  ),
                            child: const AppText('거절'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        }
        if (isCaptain) {
          action(
            '팀 해산',
            () => confirmAction(
              context,
              '팀을 해산할까요? 경기 이력이 없는 팀만 해산할 수 있어요.',
              () => l.deleteTeam(id!),
            ),
          );
        }
        heading('팀원');
        for (final member in memberIds) {
          final memberProfile = member == l.actor
              ? app.members.profile
              : app.members.matchingProfiles
                    .where((p) => p.id == member)
                    .firstOrNull;
          final memberName =
              memberProfile?.nickname ?? '팀원 ${memberIds.indexOf(member) + 1}';
          children.add(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                member == t['captain']
                    ? Icons.star_rounded
                    : Icons.person_outline,
              ),
              title: AppText(
                member == t['captain'] ? '$memberName · 팀장' : memberName,
              ),
              subtitle: member == l.actor ? const AppText('나') : null,
              trailing: isCaptain && member != l.actor
                  ? IconButton(
                      tooltip: context.tr('팀원 내보내기'),
                      onPressed: l.busy
                          ? null
                          : () => confirmAction(
                              context,
                              '$memberName 님을 팀에서 내보낼까요?',
                              () => l.removeTeamMember(id!, member),
                            ),
                      icon: const Icon(Icons.person_remove_alt_1_outlined),
                    )
                  : null,
            ),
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
              title: AppText((cup['name'] as String)),
              subtitle: AppText(statusLabel(cup['status'])),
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
        children.add(
          const _LeagueEmptyNotice(
            icon: Icons.sports_score,
            title: '경기를 찾을 수 없어요',
            message: '삭제되었거나 더 이상 접근할 수 없는 경기입니다.',
          ),
        );
      } else {
        final t = l
            .list('tournaments')
            .firstWhere((t) => t['id'] == g['tournament']);
        final allTeams = l.list('teams');
        final home = allTeams.firstWhere((team) => team['id'] == g['home']);
        final away = allTeams.firstWhere((team) => team['id'] == g['away']);
        final isRankingTournament =
            (t['tournamentType'] as String? ?? 'general') == 'ranking';
        final visibleGameStatus =
            isRankingTournament && g['status'] == 'pending'
            ? '결과 제출 · 대회 최종 공인 대기'
            : statusLabel(g['status']);

        children.add(
          _MatchHero(
            homeName: home['name'] as String,
            awayName: away['name'] as String,
            homeScore: g['homeScore'] as int?,
            awayScore: g['awayScore'] as int?,
            status: visibleGameStatus,
            tournamentName: t['name'] as String,
            isCancelled: g['status'] == 'cancelled',
            isConfirmed: g['status'] == 'confirmed',
            sport: RankingSport.values
                .byName(t['sport'] as String? ?? 'basketball')
                .label,
          ),
        );
        children.add(const SizedBox(height: 16));
        children.add(
          _LeagueSectionCard(
            title: '경기 정보',
            icon: Icons.event_note_outlined,
            child: Column(
              children: [
                _LeagueInfoRow(
                  icon: Icons.calendar_month_outlined,
                  label: '경기 일시',
                  value: '${when(g)} · ${g['minutes']}분',
                ),
                _LeagueInfoRow(
                  icon: Icons.place_outlined,
                  label: '경기 장소',
                  value: (g['place'] as String? ?? '').isEmpty
                      ? '장소 미정'
                      : g['place'] as String,
                ),
                _LeagueInfoRow(
                  icon: Icons.emoji_events_outlined,
                  label: '소속 대회',
                  value: t['name'] as String,
                  isLast: true,
                ),
              ],
            ),
          ),
        );
        children.add(const SizedBox(height: 14));

        final actionWidgets = <Widget>[
          OutlinedButton.icon(
            onPressed: () =>
                openLeague(context, kind: 'tournament', id: t['id'] as String?),
            icon: const Icon(Icons.emoji_events_outlined),
            label: const AppText('대회 상세 보기'),
          ),
        ];
        if (t['status'] == 'open' && g['status'] != 'cancelled') {
          if (l.operator ||
              t['host'] == l.actor ||
              allTeams.any(
                (team) =>
                    (team['id'] == g['home'] || team['id'] == g['away']) &&
                    team['captain'] == l.actor,
              )) {
            actionWidgets.insert(
              0,
              FilledButton.icon(
                onPressed: l.busy
                    ? null
                    : () => editLeague(context, 'score', initial: g),
                icon: const Icon(Icons.edit_note_rounded),
                label: const AppText('경기 결과 입력 · 정정'),
              ),
            );
          }
          if (!isRankingTournament &&
              g['status'] == 'pending' &&
              (l.operator || l.demo)) {
            actionWidgets.add(
              FilledButton.icon(
                onPressed: l.busy
                    ? null
                    : () => l.confirmScore(
                        id!,
                        g['revision'] as int,
                        simulation: l.demo && !l.operator,
                      ),
                icon: const Icon(Icons.check_circle_outline),
                label: AppText(
                  l.demo && !l.operator ? 'DEMO 가상 운영자 확정' : '결과 확정',
                ),
              ),
            );
          }
          if (l.canManage(t)) {
            if (g['status'] == 'scheduled') {
              actionWidgets.add(
                OutlinedButton.icon(
                  onPressed: l.busy
                      ? null
                      : () => editLeague(
                          context,
                          'game',
                          initial: g,
                          tournament: t,
                        ),
                  icon: const Icon(Icons.schedule_outlined),
                  label: const AppText('경기 시간 · 장소 수정'),
                ),
              );
            }
            actionWidgets.add(
              OutlinedButton.icon(
                onPressed: l.busy
                    ? null
                    : () => confirmAction(
                        context,
                        '경기를 취소하고 연결 일정·집계에서 제외할까요?',
                        () => l.cancelGame(id!),
                      ),
                icon: const Icon(Icons.event_busy),
                label: const AppText('경기 취소'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
              ),
            );
          }
        }
        children.add(
          _LeagueActionSection(title: '경기 관리', children: actionWidgets),
        );
        children.add(const SizedBox(height: 14));

        final history = rows(g['history']);
        children.add(
          _LeagueSectionCard(
            title: '결과 변경 이력',
            icon: Icons.history_rounded,
            trailing: AppText(
              '${history.length}건',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: history.isEmpty
                ? const _LeagueInlineEmpty(
                    icon: Icons.receipt_long_outlined,
                    message: '아직 결과 변경 이력이 없어요.',
                  )
                : Column(
                    children: [
                      for (int i = 0; i < history.length; i++)
                        _HistoryRow(
                          date: history[i]['at'] as String? ?? '-',
                          action: history[i]['action'] as String? ?? '변경',
                          score: history[i]['score']?.toString(),
                          isLast: i == history.length - 1,
                        ),
                    ],
                  ),
          ),
        );
      }
    } else if (kind == 'recent') {
      heading('최근 본 경기·대회');
      for (final r in l.list('recent:${l.actor}')) {
        children.add(
          ListTile(
            title: AppText((r['name'] as String)),
            subtitle: AppText((r['kind'] as String)),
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
            title: AppText(e.title),
            subtitle: AppText('${e.start.toLocal()} · ${e.sport}\n${e.notes}'),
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
        AppText(
          l.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          {
                'hub': '대회·경기 관리',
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
      title: AppText(title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const AppText('돌아가기'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const AppText('확인'),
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
  String tournamentType = 'general';
  String? home, away, owner;
  late DateTime start;
  late DateTime endDate;
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final l = context.read<AppState>().league;
    owner = l.actor;
    final r = widget.initial ?? {};
    id = (((r['id'] ?? l.newId(widget.kind))) as String);
    tournamentType = (r['tournamentType'] as String?) ?? 'general';
    sport =
        (((r['sport'] ??
                widget.tournament?['sport'] ??
                widget.sport ??
                'basketball'))
            as String);
    start = r['start'] == null
        ? DateTime.now().add(const Duration(days: 1))
        : dateOf(r);
    final rawEndDate = r['endDate'] as String?;
    endDate = rawEndDate == null
        ? DateTime(
            start.year,
            start.month,
            start.day + 1,
            start.hour,
            start.minute,
          )
        : DateTime.parse(rawEndDate).toLocal();
    // Older tournament records stored an end date at 00:00 because the old
    // editor did not collect a time. Preserve the old inclusive-day meaning.
    if (rawEndDate != null &&
        r['endDateTimeVersion'] != 2 &&
        endDate.hour == 0 &&
        endDate.minute == 0 &&
        endDate.second == 0) {
      endDate = DateTime(endDate.year, endDate.month, endDate.day, 23, 59);
    }
    if (endDate.isBefore(start)) endDate = start;
    home = (r['home'] as String?);
    away = (r['away'] as String?);
    for (final key in [
      'name',
      'place',
      'rules',
      'intro',
      'region',
      'maxMembers',
      'requirements',
      'minutes',
      'homeScore',
      'awayScore',
    ]) {
      final Object fallback =
          (((key == 'minutes'
                  ? 60
                  : key == 'maxMembers'
                  ? 20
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
      // Tournament duration is not user-entered. Keep a harmless internal
      // calendar duration and persist the complete end date/time separately.
      'minutes': widget.kind == 'tournament'
          ? 60
          : (int.tryParse(fields['minutes']!.text) ?? 0),
      if (widget.kind == 'tournament') ...{
        'tournamentType': tournamentType,
        'endDate': endDate.toIso8601String(),
        'endDateTimeVersion': 2,
      },
    };
    switch (widget.kind) {
      case 'team':
        ok = widget.initial == null
            ? await l.createTeam(
                (value['name'] as String),
                RankingSport.values.byName(sport),
                intro: fields['intro']!.text.trim(),
                region: fields['region']!.text.trim(),
                maxMembers: int.tryParse(fields['maxMembers']!.text) ?? -1,
              )
            : await l.updateTeam(
                id,
                name: fields['name']!.text.trim(),
                intro: fields['intro']!.text.trim(),
                region: fields['region']!.text.trim(),
                maxMembers: int.tryParse(fields['maxMembers']!.text) ?? -1,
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
        title: const AppText('계정이 바뀌었어요'),
        content: const AppText('창을 닫고 다시 열어주세요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('닫기'),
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
          labelText: context.tr(label),
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return AlertDialog(
      title: AppText(
        {
          'team': widget.initial == null ? '팀 만들기' : '팀 정보 수정',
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
              if (widget.kind == 'team') ...[
                field('region', '활동 지역', max: 40),
                field('intro', '팀 소개', max: 300, lines: 3),
                field('maxMembers', '팀 정원 (2~100명)', number: true, max: 3),
              ],
              if (['team', 'tournament'].contains(widget.kind))
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: sport,
                  decoration: InputDecoration(labelText: context.tr('종목')),
                  items: [
                    for (final s in RankingSport.values.where(
                      (s) => widget.kind != 'team' || s != RankingSport.running,
                    ))
                      DropdownMenuItem(value: s.name, child: AppText(s.label)),
                  ],
                  onChanged: widget.initial != null
                      ? null
                      : (s) => setState(() {
                          sport = s!;
                          if (sport == 'running') tournamentType = 'general';
                        }),
                ),
              if (widget.kind == 'tournament') ...[
                const SizedBox(height: 8),
                AppText('대회 유형', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  key: const Key('league-tournament-type'),
                  showSelectedIcon: false,
                  segments: [
                    if (sport != 'running')
                      const ButtonSegment<String>(
                        value: 'ranking',
                        icon: Icon(Icons.emoji_events_outlined),
                        label: AppText('랭킹전'),
                      ),
                    const ButtonSegment<String>(
                      value: 'general',
                      icon: Icon(Icons.sports_outlined),
                      label: AppText('일반 대회'),
                    ),
                  ],
                  selected: {tournamentType},
                  onSelectionChanged: widget.initial != null
                      ? null
                      : (value) => setState(() => tournamentType = value.first),
                ),
                const SizedBox(height: 6),
                AppText(
                  tournamentType == 'ranking'
                      ? '농구·축구 랭킹전은 팀장이 전체 경기 결과를 제출하고 대회를 종료한 뒤 운영자 1명이 최종 승인하면 공식 랭킹에 반영됩니다.'
                      : '일반 대회는 대회 내부 순위만 관리하며 공식 랭킹에는 반영되지 않습니다.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (widget.initial != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: AppText('대회 유형은 생성 후 변경할 수 없습니다.'),
                  ),
              ],
              if (widget.kind == 'game')
                for (final side in ['home', 'away'])
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: side == 'home' ? home : away,
                    decoration: InputDecoration(
                      labelText: context.tr(side == 'home' ? '홈 팀' : '원정 팀'),
                    ),
                    items: [
                      for (final t
                          in l.list('teams').where((t) => t['sport'] == sport))
                        DropdownMenuItem(
                          value: t['id'] as String,
                          child: AppText((t['name'] as String)),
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
                  key: const Key('league-start-date-time'),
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
                            setState(() {
                              start = DateTime(
                                d.year,
                                d.month,
                                d.day,
                                t.hour,
                                t.minute,
                              );
                              if (widget.kind == 'tournament' &&
                                  endDate.isBefore(start)) {
                                endDate = start;
                              }
                            });
                          }
                        },
                  child: AppText(
                    '${widget.kind == "tournament" ? "시작 일시" : "일시"}: ${when({'start': start.toIso8601String()})}',
                  ),
                ),
                if (widget.kind == 'tournament')
                  OutlinedButton.icon(
                    key: const Key('league-end-date-time'),
                    onPressed: saving
                        ? null
                        : () async {
                            final selected = await showDatePicker(
                              context: context,
                              initialDate: endDate,
                              firstDate: DateTime(
                                start.year,
                                start.month,
                                start.day,
                              ),
                              lastDate: DateTime(2100, 12, 31),
                            );
                            if (selected == null || !context.mounted) return;
                            final selectedTime = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.fromDateTime(endDate),
                            );
                            if (selectedTime != null && mounted) {
                              setState(
                                () => endDate = DateTime(
                                  selected.year,
                                  selected.month,
                                  selected.day,
                                  selectedTime.hour,
                                  selectedTime.minute,
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.event_available_outlined),
                    label: AppText(
                      '종료 일시: ${when({'start': endDate.toIso8601String()})}',
                    ),
                  ),
                if (widget.kind != 'tournament')
                  field('minutes', '운동 시간(분)', number: true, max: 4),
                field('place', '장소'),
              ],
              if (widget.kind == 'tournament') ...[
                field('rules', '대회 방식', max: 500, lines: 2),
                field('requirements', '참가 조건', max: 500, lines: 2),
              ],
              if (widget.kind == 'score') ...[
                const AppText(
                  '팀장 제출 → 운영자 확정 후 반영. 정정 제출 시 기존 성적은 확정 전까지 집계에서 제외됩니다.',
                ),
                field('homeScore', '홈 점수', number: true, max: 4),
                field('awayScore', '원정 점수', number: true, max: 4),
              ],
              if (widget.kind == 'meeting')
                const AppText(
                  '이 기기의 다른 계정에서 수락하면 양쪽 캘린더에 등록됩니다. 다른 PC로 전송되지 않습니다.',
                ),
              if (error != null)
                AppText(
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
          child: const AppText('취소'),
        ),
        FilledButton(
          key: const Key('league-save'),
          onPressed: saving || l.busy ? null : save,
          child: AppText(saving ? '저장 중' : '저장'),
        ),
      ],
    );
  }
}
