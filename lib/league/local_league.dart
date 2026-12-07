import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../members/member_store.dart';
import '../calendar/workout_event.dart';
import '../ranking/ranking_data.dart';
import '../running/running_record.dart';
import 'example_league.dart';

typedef LeagueRow = Map<String, dynamic>;
List<LeagueRow> rows(dynamic value) => (value as List? ?? [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
List<String> ids(dynamic value) => List<String>.from(value as List? ?? []);
DateTime dateOf(LeagueRow r) => DateTime.parse(r['start'] as String).toLocal();

/// Device-only league data. Each mutation persists a complete snapshot before
/// publishing it; demos and login modes have separate workspaces.
class LocalLeague extends ChangeNotifier {
  LocalLeague({MemberStore? store, this.seedExamples = false})
    : store = store ?? MemoryMemberStore();
  final MemberStore store;

  /// When true (the real app), every workspace gets example teams and
  /// tournaments so a new user can browse, apply and join right away.
  final bool seedExamples;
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
        _migrateLegacySnapshot(loaded);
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

  /// Keeps existing device snapshots usable after tournament end dates and
  /// the built-in DEMO ranking example were introduced.
  void _migrateLegacySnapshot(LeagueRow root) {
    for (final workspaceId in root.keys.toList()) {
      final workspace = Map<String, dynamic>.from(root[workspaceId] as Map);
      final tournaments = rows(workspace['tournaments']);
      var changed = false;
      for (final tournament in tournaments) {
        final rawEndDate = tournament['endDate'] as String?;
        final hasDateTimeEnd = tournament['endDateTimeVersion'] == 2;
        if (rawEndDate == null) {
          final start = dateOf(tournament);
          tournament['endDate'] = DateTime(
            start.year,
            start.month,
            start.day,
            23,
            59,
          ).toIso8601String();
          changed = true;
        } else if (!hasDateTimeEnd) {
          final oldEnd = DateTime.parse(rawEndDate).toLocal();
          // The previous date-only editor saved 00:00. Treat that as the end
          // of the selected day so legacy tournaments keep their old meaning.
          if (oldEnd.hour == 0 &&
              oldEnd.minute == 0 &&
              oldEnd.second == 0) {
            tournament['endDate'] = DateTime(
              oldEnd.year,
              oldEnd.month,
              oldEnd.day,
              23,
              59,
            ).toIso8601String();
          }
          tournament['endDateTimeVersion'] = 2;
          changed = true;
        }
        if (tournament['endDateTimeVersion'] != 2) {
          tournament['endDateTimeVersion'] = 2;
          changed = true;
        }
        final isLegacyDemoSoccerCup =
            workspaceId.startsWith('demo:') &&
            tournament['demo'] == true &&
            tournament['id'] == 'cup-soccer' &&
            tournament['status'] == 'finished';
        if (isLegacyDemoSoccerCup &&
            (tournament['tournamentType'] == null ||
                tournament['tournamentType'] == 'general')) {
          tournament['tournamentType'] = 'ranking';
          if (tournament['certificationStatus'] == null ||
              tournament['certificationStatus'] == 'not_required') {
            tournament['certificationStatus'] = 'pending';
          }
          changed = true;
        }
      }
      if (changed) {
        workspace['tournaments'] = tournaments;
        root[workspaceId] = workspace;
      }
    }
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
            for (final application in rows(r['applications'])) {
              require(
                application['id'] is String &&
                    application['applicant'] is String &&
                    ['pending', 'approved', 'rejected', 'cancelled'].contains(
                      application['status'],
                    ),
                '팀 가입 신청 데이터 오류',
              );
            }
          } else {
            dateOf(r);
            require(r['minutes'] is int && r['place'] is String, '일정 데이터 오류');
          }
          if (key == 'tournaments') {
            final tournamentType = r['tournamentType'] ?? 'general';
            final certificationStatus = r['certificationStatus'] ??
                (tournamentType == 'ranking' ? 'pending' : 'not_required');
            require(
              r['name'] is String &&
                  r['host'] is String &&
                  ['basketball', 'soccer', 'running'].contains(r['sport']) &&
                  ['open', 'finished', 'cancelled'].contains(r['status']) &&
                  ['ranking', 'general'].contains(tournamentType) &&
                  ['not_required', 'pending', 'approved', 'rejected'].contains(
                    certificationStatus,
                  ),
              '대회 데이터 오류',
            );
            ids(r['participants']);
            rows(r['certificationHistory']);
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
    final previousScope = scope;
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
    if (seedExamples && scope != null && scope != previousScope) {
      Future<void>.microtask(ensureExamples);
    }
  }

  static const examplesVersion = 1;

  /// Adds example teams, tournaments and games once per workspace. Rows are
  /// marked `example: true`, owned by fictional members, and never replace
  /// anything the user created.
  Future<bool> ensureExamples() async {
    if (actor == null || data['examplesVersion'] == examplesVersion) {
      return false;
    }
    return change((d) {
      if (d['examplesVersion'] == examplesVersion) return;
      final seed = exampleLeagueRows(DateTime.now(), demo: demo);
      for (final key in ['teams', 'tournaments', 'games']) {
        final existing = rows(d[key]);
        final taken = existing.map((r) => r['id']).toSet();
        d[key] = [
          ...existing,
          ...seed[key]!.where((r) => !taken.contains(r['id'])),
        ];
      }
      d['examplesVersion'] = examplesVersion;
    });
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
  Future<bool> createTeam(
    String name,
    RankingSport sport, {
    String intro = '',
    String region = '',
    int maxMembers = 20,
  }) => change((d) {
    require(
      sport != RankingSport.running &&
          name.trim().length >= 2 &&
          name.trim().length <= 30,
      '팀 이름은 2~30자, 종목은 농구·축구를 선택해주세요.',
    );
    require(
      intro.trim().length <= 300 && region.trim().length <= 40,
      '팀 소개는 300자, 활동 지역은 40자 이내로 입력해주세요.',
    );
    require(maxMembers >= 2 && maxMembers <= 100, '팀 정원은 2~100명으로 설정해주세요.');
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
      'intro': intro.trim(),
      'region': region.trim(),
      'maxMembers': maxMembers,
      'applications': <LeagueRow>[],
      'createdAt': DateTime.now().toIso8601String(),
      'demo': demo,
    });
  });

  Future<bool> updateTeam(
    String id, {
    required String name,
    required String intro,
    required String region,
    required int maxMembers,
  }) => change((d) {
    final team = getRow(d, 'teams', id);
    require(team['captain'] == actor || operator, '팀장만 팀 정보를 수정할 수 있어요.');
    final cleanName = name.trim();
    final cleanIntro = intro.trim();
    final cleanRegion = region.trim();
    final members = ids(team['members']);
    require(cleanName.length >= 2 && cleanName.length <= 30, '팀 이름은 2~30자로 입력해주세요.');
    require(cleanIntro.length <= 300 && cleanRegion.length <= 40, '팀 소개는 300자, 활동 지역은 40자 이내로 입력해주세요.');
    require(maxMembers >= 2 && maxMembers <= 100, '팀 정원은 2~100명으로 설정해주세요.');
    require(maxMembers >= members.length, '현재 팀원 수보다 적은 정원으로 변경할 수 없어요.');
    require(
      !rows(d['teams']).any((t) => t['id'] != id && t['name'] == cleanName && t['sport'] == team['sport']),
      '같은 종목에 같은 팀 이름이 있어요.',
    );
    put(d, 'teams', {
      ...team,
      'name': cleanName,
      'intro': cleanIntro,
      'region': cleanRegion,
      'maxMembers': maxMembers,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  });

  List<LeagueRow> applicationsForActor({bool incoming = false}) {
    if (actor == null) return const [];
    final result = <LeagueRow>[];
    for (final team in list('teams')) {
      for (final application in rows(team['applications'])) {
        final relevant = incoming
            ? team['captain'] == actor && application['status'] == 'pending'
            : application['applicant'] == actor;
        if (relevant) {
          result.add({
            ...application,
            'teamId': team['id'],
            'teamName': team['name'],
            'teamSport': team['sport'],
            'teamCaptain': team['captain'],
          });
        }
      }
    }
    result.sort((a, b) =>
        ((b['createdAt'] as String?) ?? '').compareTo(
          (a['createdAt'] as String?) ?? '',
        ));
    return result;
  }

  String? teamApplicationStatus(String teamId, String applicantId) {
    final team = list('teams').where((t) => t['id'] == teamId).firstOrNull;
    if (team == null) return null;
    final applications = rows(team['applications'])
        .where((a) => a['applicant'] == applicantId)
        .toList();
    return applications.isEmpty ? null : applications.last['status'] as String?;
  }

  Future<bool> requestTeamJoin(
    String id, {
    required String applicantName,
    String message = '',
  }) => change((d) {
    final team = getRow(d, 'teams', id);
    final members = ids(team['members']);
    final applications = rows(team['applications']);
    final capacity = team['maxMembers'] as int? ?? 30;
    require(!members.contains(actor), '이미 가입한 팀이에요.');
    require(team['captain'] != actor, '내가 만든 팀이에요.');
    require(members.length < capacity, '팀 정원이 가득 찼어요.');
    require(
      !applications.any(
        (a) => a['applicant'] == actor && a['status'] == 'pending',
      ),
      '이미 가입 신청을 보냈어요.',
    );
    require(applicantName.trim().isNotEmpty, '신청자 이름을 확인해주세요.');
    require(message.trim().length <= 200, '가입 메시지는 200자 이내로 입력해주세요.');
    put(d, 'teams', {
      ...team,
      'applications': [
        ...applications,
        {
          'id': newId('team-application'),
          'applicant': actor,
          'applicantName': applicantName.trim(),
          'message': message.trim(),
          'createdAt': DateTime.now().toIso8601String(),
          'status': 'pending',
        },
      ],
    });
  });

  Future<bool> respondTeamApplication(
    String teamId,
    String applicationId, {
    required bool approve,
  }) => change((d) {
    final team = getRow(d, 'teams', teamId);
    require(team['captain'] == actor || operator, '팀장만 가입 신청을 처리할 수 있어요.');
    final applications = rows(team['applications']);
    final index = applications.indexWhere((a) => a['id'] == applicationId);
    require(index >= 0, '가입 신청을 찾을 수 없어요.');
    final application = applications[index];
    require(application['status'] == 'pending', '이미 처리된 신청이에요.');
    final members = ids(team['members']);
    if (approve) {
      require(!members.contains(application['applicant']), '이미 팀에 가입한 회원이에요.');
      require(
        members.length < (team['maxMembers'] as int? ?? 30),
        '팀 정원이 가득 차서 승인할 수 없어요.',
      );
      members.add(application['applicant'] as String);
    }
    applications[index] = {
      ...application,
      'status': approve ? 'approved' : 'rejected',
      'handledAt': DateTime.now().toIso8601String(),
      'handledBy': actor,
    };
    put(d, 'teams', {
      ...team,
      'members': members,
      'applications': applications,
    });
  });

  Future<bool> simulateDemoTeamApplication(
    String teamId,
    String applicationId, {
    required bool approve,
  }) => change((d) {
    require(demo, 'DEMO 계정에서만 상대 응답을 시뮬레이션할 수 있어요.');
    final team = getRow(d, 'teams', teamId);
    require(
      team['demo'] == true && team['captain'] != actor,
      '시연용 상대 팀의 신청만 시뮬레이션할 수 있어요.',
    );
    final applications = rows(team['applications']);
    final index = applications.indexWhere((a) => a['id'] == applicationId);
    require(index >= 0, '가입 신청을 찾을 수 없어요.');
    final application = applications[index];
    require(
      application['applicant'] == actor && application['status'] == 'pending',
      '내가 보낸 대기 중인 신청만 시뮬레이션할 수 있어요.',
    );
    final members = ids(team['members']);
    if (approve) {
      require(
        members.length < (team['maxMembers'] as int? ?? 30),
        '팀 정원이 가득 찼어요.',
      );
      if (!members.contains(actor)) members.add(actor!);
    }
    applications[index] = {
      ...application,
      'status': approve ? 'approved' : 'rejected',
      'handledAt': DateTime.now().toIso8601String(),
      'handledBy': 'DEMO 상대 시뮬레이션',
      'simulatedResponse': true,
    };
    put(d, 'teams', {
      ...team,
      'members': members,
      'applications': applications,
    });
  });

  Future<bool> cancelTeamApplication(String teamId, String applicationId) =>
      change((d) {
        final team = getRow(d, 'teams', teamId);
        final applications = rows(team['applications']);
        final index = applications.indexWhere((a) => a['id'] == applicationId);
        require(index >= 0, '가입 신청을 찾을 수 없어요.');
        final application = applications[index];
        require(application['applicant'] == actor, '본인의 신청만 취소할 수 있어요.');
        require(application['status'] == 'pending', '대기 중인 신청만 취소할 수 있어요.');
        applications[index] = {
          ...application,
          'status': 'cancelled',
          'handledAt': DateTime.now().toIso8601String(),
        };
        put(d, 'teams', {...team, 'applications': applications});
      });

  Future<bool> leaveTeam(String id) => change((d) {
    final team = getRow(d, 'teams', id);
    final members = ids(team['members']);
    require(members.contains(actor), '가입한 팀이 아니에요.');
    require(team['captain'] != actor, '팀장은 탈퇴 전에 팀장 권한을 넘기거나 팀을 해산해야 해요.');
    put(d, 'teams', {
      ...team,
      'members': members.where((v) => v != actor).toList(),
    });
  });

  Future<bool> removeTeamMember(String id, String memberId) => change((d) {
    final team = getRow(d, 'teams', id);
    require(team['captain'] == actor || operator, '팀장만 팀원을 내보낼 수 있어요.');
    require(memberId != team['captain'], '팀장은 팀원 내보내기 대상이 될 수 없어요.');
    final members = ids(team['members']);
    require(members.contains(memberId), '해당 회원은 팀원이 아니에요.');
    put(d, 'teams', {
      ...team,
      'members': members.where((member) => member != memberId).toList(),
    });
  });

  // Compatibility for older callers: joining now creates an application,
  // while leaving remains an explicit membership change.
  Future<bool> joinTeam(String id, bool join) => join
      ? requestTeamJoin(id, applicantName: actor ?? '회원')
      : leaveTeam(id);

  Future<bool> deleteTeam(String id) => change((d) {
    final team = getRow(d, 'teams', id);
    require(team['captain'] == actor || operator, '팀장만 팀을 해산할 수 있어요.');
    require(
      !rows(d['games']).any((g) => g['home'] == id || g['away'] == id),
      '경기 이력이 있는 팀은 해산할 수 없어요.',
    );
    d['teams'] = rows(d['teams']).where((t) => t['id'] != id).toList();
  });
  Future<bool> saveTournament(LeagueRow value) => change((d) {
    final existing = rows(
      d['tournaments'],
    ).where((t) => t['id'] == value['id']).firstOrNull;
    require(existing == null || canManage(existing), '주최자 또는 운영자만 변경할 수 있어요.');
    final tournamentType =
        (value['tournamentType'] as String?) ??
        (existing?['tournamentType'] as String?) ??
        'general';
    require(
      ['ranking', 'general'].contains(tournamentType),
      '대회 유형을 선택해주세요.',
    );
    require(
      existing == null ||
          tournamentType == (existing['tournamentType'] as String? ?? 'general'),
      '대회 유형은 생성 후 변경할 수 없어요. 공인 심사 이력을 보호하기 위한 제한입니다.',
    );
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
      tournamentType != 'ranking' || value['sport'] != 'running',
      '현재 공식 랭킹전은 농구·축구만 지원합니다. 러닝 대회는 일반 대회로 등록해주세요.',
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
    final minutes = value['minutes'] as int? ?? 60;
    final rawEndDate = (value['endDate'] as String?) ??
        (existing?['endDate'] as String?);
    final endDate = rawEndDate == null
        ? DateTime(start.year, start.month, start.day, 23, 59)
        : DateTime.parse(rawEndDate).toLocal();
    require(
      start.year >= 2000 &&
          start.year <= 2100 &&
          minutes >= 10 &&
          minutes <= 720 &&
          !endDate.isBefore(start),
      '대회 날짜와 일정을 확인해주세요. 종료 일시는 시작 일시보다 빠를 수 없어요.',
    );
    require(
      existing == null || existing['sport'] == value['sport'],
      '생성한 대회의 종목은 변경할 수 없어요.',
    );
    put(d, 'tournaments', {
      ...value,
      'minutes': minutes,
      'endDate': endDate.toIso8601String(),
      'endDateTimeVersion': 2,
      'tournamentType': tournamentType,
      'certificationStatus': existing?['certificationStatus'] ??
          (tournamentType == 'ranking' ? 'pending' : 'not_required'),
      'certificationHistory': existing?['certificationHistory'] ?? <LeagueRow>[],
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
      final tournamentGames = rows(d['games'])
          .where((g) => g['tournament'] == id && g['status'] != 'cancelled')
          .toList();
      final isRankingTournament =
          (t['tournamentType'] as String? ?? 'general') == 'ranking';
      if (isRankingTournament) {
        require(
          tournamentGames.isNotEmpty,
          '랭킹전은 최소 1개 이상의 경기가 필요해요.',
        );
        require(
          tournamentGames.every((g) =>
              ['pending', 'confirmed'].contains(g['status']) &&
              g['homeScore'] is int &&
              g['awayScore'] is int),
          '모든 경기의 결과를 팀장이 먼저 제출해야 대회를 종료할 수 있어요.',
        );
      } else {
        require(
          tournamentGames.every((g) => g['status'] == 'confirmed'),
          '미확정 경기 결과를 먼저 처리해주세요.',
        );
      }
    }
    final next = {...t, 'status': status};
    if (status == 'open' &&
        (t['tournamentType'] as String? ?? 'general') == 'ranking' &&
        (t['certificationStatus'] as String? ?? 'pending') == 'approved') {
      next['certificationStatus'] = 'pending';
      next.remove('certifiedBy');
      next.remove('certifiedAt');
      next.remove('certificationNote');
      next.remove('demoCertification');
      next['certificationHistory'] = [
        ...rows(t['certificationHistory']),
        {
          'status': 'reopened',
          'reviewer': actor,
          'at': DateTime.now().toIso8601String(),
          'note': '대회 재개로 기존 공인을 무효화하고 재심사 대기',
        },
      ];
    }
    put(d, 'tournaments', next);
  });
  List<LeagueRow> get certificationQueue => list('tournaments')
      .where(
        (t) =>
            (t['tournamentType'] as String? ?? 'general') == 'ranking' &&
            (t['certificationStatus'] as String? ?? 'pending') == 'pending' &&
            t['status'] == 'finished',
      )
      .toList()
    ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));

  Future<bool> reviewTournamentCertification(
    String id, {
    required bool approve,
    String note = '',
  }) => change((d) {
    require(operator && !demo, '운영자 권한이 필요해요.');
    final t = getRow(d, 'tournaments', id);
    require(t['host'] != actor, '대회 주최자는 본인 대회를 공인할 수 없어요.');
    require(
      (t['tournamentType'] as String? ?? 'general') == 'ranking',
      '랭킹전으로 등록된 대회만 공인 심사할 수 있어요.',
    );
    require(t['status'] == 'finished', '대회 종료 후 최종 결과를 심사할 수 있어요.');
    require(
      (t['certificationStatus'] as String? ?? 'pending') == 'pending',
      '현재 공인 심사 대기 상태가 아니에요.',
    );
    final games = rows(d['games'])
        .where((g) => g['tournament'] == id && g['status'] != 'cancelled')
        .toList();
    require(games.isNotEmpty, '심사할 경기 결과가 없어요.');
    require(
      games.every((g) =>
          ['pending', 'confirmed'].contains(g['status']) &&
          g['homeScore'] is int &&
          g['awayScore'] is int),
      '아직 결과가 제출되지 않은 경기가 있어요. 주최자에게 결과 제출을 요청해주세요.',
    );
    require(note.trim().length <= 300, '심사 의견은 300자 이내로 입력해주세요.');
    final now = DateTime.now().toIso8601String();
    final status = approve ? 'approved' : 'rejected';
    // A single tournament-level operator decision finalizes every submitted score.
    if (approve) {
      for (final game in games.where((g) => g['status'] == 'pending')) {
        put(d, 'games', {
          ...game,
          'status': 'confirmed',
          'revision': (game['revision'] as int) + 1,
          'history': [
            ...rows(game['history']),
            {
              'action': '대회 최종 공인 승인으로 경기 결과 일괄 확정',
              'by': actor,
              'at': now,
            },
          ],
        });
      }
    }
    put(d, 'tournaments', {
      ...t,
      'certificationStatus': status,
      'certifiedBy': actor,
      'certifiedAt': now,
      'certificationNote': note.trim(),
      'certificationHistory': [
        ...rows(t['certificationHistory']),
        {
          'status': status,
          'reviewer': actor,
          'at': now,
          'note': note.trim(),
        },
      ],
    });
  });

  /// Approves a ranking tournament only inside an isolated DEMO workspace.
  /// This deliberately does not grant real operator certification.
  Future<bool> demoApproveTournamentCertification(String id) => change((d) {
    require(demo, '시연용 승인은 DEMO 계정에서만 사용할 수 있어요.');
    final t = getRow(d, 'tournaments', id);
    require(t['demo'] == true, '시연용 대회에만 DEMO 승인을 적용할 수 있어요.');
    require(
      (t['tournamentType'] as String? ?? 'general') == 'ranking',
      '랭킹전으로 등록된 대회만 공인 심사할 수 있어요.',
    );
    require(t['status'] == 'finished', '대회 종료 후 시연 승인을 진행할 수 있어요.');
    require(
      (t['certificationStatus'] as String? ?? 'pending') == 'pending',
      '현재 공인 심사 대기 상태가 아니에요.',
    );
    final games = rows(d['games'])
        .where((g) => g['tournament'] == id && g['status'] != 'cancelled')
        .toList();
    require(games.isNotEmpty, '심사할 경기 결과가 없어요.');
    require(
      games.every((g) =>
          ['pending', 'confirmed'].contains(g['status']) &&
          g['homeScore'] is int &&
          g['awayScore'] is int),
      '아직 결과가 제출되지 않은 경기가 있어요. 먼저 경기 결과를 입력해주세요.',
    );

    final now = DateTime.now().toIso8601String();
    const note = 'DEMO 시연 승인 (실제 공인 심사 아님)';
    for (final game in games.where((g) => g['status'] == 'pending')) {
      put(d, 'games', {
        ...game,
        'status': 'confirmed',
        'revision': (game['revision'] as int) + 1,
        'history': [
          ...rows(game['history']),
          {
            'action': 'DEMO 시연 승인으로 경기 결과 일괄 확정',
            'by': actor,
            'at': now,
          },
        ],
      });
    }
    put(d, 'tournaments', {
      ...t,
      'certificationStatus': 'approved',
      'demoCertification': true,
      'certifiedBy': actor,
      'certifiedAt': now,
      'certificationNote': note,
      'certificationHistory': [
        ...rows(t['certificationHistory']),
        {
          'status': 'approved',
          'reviewer': actor,
          'at': now,
          'note': note,
          'demo': true,
        },
      ],
    });
  });

  Future<bool> requestTournamentRecertification(String id) => change((d) {
    final t = getRow(d, 'tournaments', id);
    require(t['host'] == actor, '대회 주최자만 재심사를 요청할 수 있어요.');
    require(
      (t['tournamentType'] as String? ?? 'general') == 'ranking' &&
          t['status'] == 'finished',
      '종료된 랭킹전만 재심사를 요청할 수 있어요.',
    );
    require(
      (t['certificationStatus'] as String? ?? 'pending') == 'rejected',
      '거절된 대회만 재심사를 요청할 수 있어요.',
    );
    final now = DateTime.now().toIso8601String();
    put(d, 'tournaments', {
      ...t,
      'certificationStatus': 'pending',
      'certificationRequestedAt': now,
      'certificationHistory': [
        ...rows(t['certificationHistory']),
        {
          'status': 'resubmitted',
          'reviewer': actor,
          'at': now,
          'note': '주최자가 공인 재심사를 요청함',
        },
      ],
    });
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
      operator || t['host'] == actor || h['captain'] == actor || a['captain'] == actor,
      '대회 주최자, 해당 팀장 또는 운영자만 결과를 입력할 수 있어요.',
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
      (t['tournamentType'] as String? ?? 'general') != 'ranking',
      '랭킹전은 경기별 확정 없이 대회 종료 후 운영자 1회 최종 승인으로 처리합니다.',
    );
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
  List<SportRankingEntry> standings({
    String? tournament,
    bool officialOnly = false,
  }) {
    final teams = list('teams'), tournaments = list('tournaments');
    final games = list('games').where((g) {
      final event = tournaments.where((t) => t['id'] == g['tournament']).firstOrNull;
      if (event == null || g['status'] != 'confirmed') return false;
      if (tournament != null && g['tournament'] != tournament) return false;
      if (event['status'] == 'cancelled') return false;
      if (officialOnly) {
        return event['status'] == 'finished' &&
            (event['tournamentType'] as String? ?? 'general') == 'ranking' &&
            (event['certificationStatus'] as String? ?? 'not_required') == 'approved';
      }
      return true;
    });
    return [
      // 공식 순위는 공인된 경기를 치른 팀만 넣는다 (경기가 없는 팀은 제외).
      for (final team in teams.where(
        (t) =>
            (tournament == null && !officialOnly) ||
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
    require(
      rows(d['tournaments']).every((t) => t['example'] == true),
      '이미 대회가 있어요.',
    );
    final now = DateTime.now();
    List<LeagueRow> examples(String key) =>
        rows(d[key]).where((r) => r['example'] == true).toList();
    d['teams'] = [
      ...examples('teams'),
      for (final s in ['basketball', 'soccer'])
        for (int n = 0; n < 2; n++)
          {
            'id': 'demo-$s-$n',
            'name':
                '${s == 'basketball' ? '코트' : '필드'} ${n == 0 ? '우리 팀' : '상대 팀'}',
            'sport': s,
            'captain': n == 0 ? actor : 'demo-opponent',
            'members': [n == 0 ? actor : 'demo-opponent'],
            'intro': n == 0 ? '함께 성장하고 즐겁게 운동하는 팀이에요.' : '새로운 팀원을 기다리고 있어요.',
            'region': '서울 동작구',
            'maxMembers': 12,
            'applications': <LeagueRow>[],
            'demo': true,
          },
    ];
    d['tournaments'] = [
      ...examples('tournaments'),
      for (final s in ['basketball', 'soccer'])
        {
          'id': 'cup-$s',
          'name': '캠퍼스 ${s == 'basketball' ? '농구' : '축구'}컵',
          'sport': s,
          'host': actor,
          'start': now.subtract(const Duration(days: 7)).toIso8601String(),
          'endDate': DateTime(
            now.year,
            now.month,
            now.day + (s == 'soccer' ? -2 : 2),
            23,
            59,
          ).toIso8601String(),
          'endDateTimeVersion': 2,
          'minutes': 120,
          'place': '학교 운동장',
          'rules': '리그전 · 가상 대회',
          'requirements': '시연용',
          'status': s == 'soccer' ? 'finished' : 'open',
          'tournamentType': s == 'soccer' ? 'ranking' : 'general',
          'certificationStatus': s == 'soccer' ? 'pending' : 'not_required',
          'demo': true,
          'participants': <String>[],
        },
      {
        'id': 'upcoming',
        'name': '겨울 3대3 챌린지',
        'sport': 'basketball',
        'host': actor,
        'start': now.add(const Duration(days: 3)).toIso8601String(),
        'endDate': DateTime(now.year, now.month, now.day + 4, 23, 59)
            .toIso8601String(),
        'endDateTimeVersion': 2,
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
      ...examples('games'),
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
