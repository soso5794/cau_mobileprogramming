import '../members/email_verification.dart';
import 'dart:convert';
import '../group_merge/merge_model.dart';
import '../members/member_repository.dart';
import '../members/member_models.dart';
import '../members/member_store.dart';
import '../admin/admin_gateway.dart';
import '../admin/operations_data.dart';
import '../calendar/workout_event.dart';
import '../community/community_data.dart';
import '../ranking/ranking_data.dart';
import '../recruitment/recruitment.dart';
import '../features/workout_qr_session.dart';
import 'shared_api.dart';
import 'input_limits.dart';

/// Server-authoritative data. The old local store remains a separate migration source.
class SharedMemberRepository extends MemberRepository {
  SharedMemberRepository({
    required super.store,
    required this.sessionStore,
    SharedApi? api,
  }) : api = api ?? SharedApi();
  final MemberStore sessionStore;
  final SharedApi api;
  String? _token;
  String? _selectedDemoPersonaId;
  List<MemberProfile> _matches = [];
  @override
  List<MemberProfile> get matchingProfiles {
    // The shared DEMO workspace uses real server-issued sessions, while the
    // built-in sample profiles remain public matching candidates for both
    // real members and DEMO visitors.
    final all = <String, MemberProfile>{
      for (final p in MemberRepository.demoProfiles)
        p.id: MemberProfile.fromJson({...p.toJson(), 'email': ''}),
      for (final p in _matches) p.id: p,
      if (_demo)
        for (final p in super.matchingProfiles) p.id: p,
    };
    all.remove(_current?.id);
    if (_current?.isDemo == true) {
      all.remove(_selectedDemoPersonaId);
      all.removeWhere(
        (_, profile) =>
            profile.isDemo && profile.nickname == _current?.nickname,
      );
    }
    return List.unmodifiable(all.values);
  }

  bool _demo = false, _operator = false;
  bool _emailVerified = false;
  @override
  bool get emailVerified => !_demo && _current != null && _emailVerified;
  @override
  Future<EmailChallenge> requestEmailVerification(
    String email, {
    bool forSignup = false,
  }) async {
    final error = MemberValidation.email(email);
    if (error != null) throw MemberFailure(error);
    final data = await api.call('email-request', {
      'email': email,
      if (forSignup) 'purpose': 'signup',
    });
    return EmailChallenge(
      data['challengeId'] as String,
      data['expiresInSeconds'] as int,
      data['retryAfterSeconds'] as int,
    );
  }

  Map<String, String> _proof(String email, EmailProof? proof) {
    if (proof == null ||
        proof.email != MemberValidation.normalizeEmail(email)) {
      throw const MemberFailure('현재 이메일로 인증번호를 받아 입력해주세요.');
    }
    return proof.toJson();
  }

  @override
  Future<void> confirmEmailVerification(EmailProof proof) async {
    await _action('email-confirm', _proof(current?.email ?? '', proof));
  }

  MemberProfile? _current;
  List<MemberProfile> _members = [];
  Map<String, int> _versions = {};
  int _operationsVersion = 0;
  OperationsData _sharedOperations = OperationsData(
    rankings: [],
    posts: [],
    sportRankings: [],
  );
  @override
  bool get sharedMode => true;
  @override
  bool get isOperator => !_demo && _operator && _token != null;
  @override
  MemberProfile? get current => _demo ? super.current : _current;
  @override
  List<MemberProfile> get managedMembers =>
      isOperator ? List.unmodifiable(_members) : const [];
  @override
  OperationsData get operations => _demo ? super.operations : _sharedOperations;

  void _apply(Map<String, dynamic> data) {
    final profile = MemberProfile.fromJson(
      Map<String, dynamic>.from(data['profile'] as Map),
    );
    final members = (data['profiles'] as List)
        .map((p) => MemberProfile.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();
    final versions = Map<String, int>.from(data['versions'] as Map);
    final ops = OperationsData.fromJson(
      Map<String, dynamic>.from(data['operations'] as Map),
    );
    _matches = (data['matchingProfiles'] as List? ?? [])
        .map((p) => MemberProfile.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();
    _emailVerified = data['emailVerified'] == true;
    _current = profile;
    if (data['role'] == 'demo') {
      _selectedDemoPersonaId = MemberRepository.demoProfiles
          .where((p) => p.nickname == profile.nickname)
          .firstOrNull
          ?.id;
    } else {
      _selectedDemoPersonaId = null;
    }
    _members = members;
    _versions = versions;
    _sharedOperations = ops;
    _operationsVersion = data['operationsVersion'] as int;
    _operator = data['role'] == 'operator';
    sessionId = profile.id;
  }

  Future<void> _accept(Map<String, dynamic> data, bool remember) async {
    final token = data['token'] as String;
    await sessionStore.write(jsonEncode({'token': remember ? token : null}));
    _apply(data);
    _token = token;
    ApiSession.token = token;
    _demo = false;
  }

  @override
  Future<void> restore() async {
    // Never overwrite or auto-upload the previous browser accounts.
    final raw = await sessionStore.read();
    if (raw == null) return;
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    _token = saved['token'] as String?;
    if (_token == null) return;
    try {
      await refresh();
      ApiSession.token = _token;
    } on SharedApiFailure catch (e) {
      if (e.code != 'SESSION_EXPIRED') rethrow;
      _token = null;
      await sessionStore.write('{"token":null}');
    }
  }

  @override
  Future<void> refresh() async {
    if (_demo || _token == null) return;
    _apply(await api.call('state', {}, token: _token));
  }

  @override
  Future<void> checkSignupAvailability(String email, String nickname) async {
    final emailError = MemberValidation.email(email);
    if (emailError != null) throw MemberFailure(emailError, field: 'email');
    final nameError = MemberValidation.nickname(nickname);
    if (nameError != null) throw MemberFailure(nameError, field: 'nickname');
    final result = await api.call('signup-check', {
      'email': email,
      'nickname': nickname.trim(),
    });
    if (result['available'] != true) {
      throw const MemberFailure('중복 확인 결과를 받지 못했어요. 다시 시도해주세요.');
    }
  }

  @override
  Future<void> signUp(
    String nickname,
    String email,
    String password,
    bool agreed, {
    EmailProof? emailProof,
  }) async {
    final error =
        MemberValidation.nickname(nickname) ??
        MemberValidation.email(email) ??
        MemberValidation.password(password);
    if (error != null) throw MemberFailure(error);
    if (!agreed) throw const MemberFailure('프로토타입 이용 안내를 확인해주세요.');
    await _accept(
      await api.call('signup', {
        'nickname': nickname.trim(),
        'email': email,
        'password': password,
        'agreed': agreed,
        ..._proof(email, emailProof),
      }),
      true,
    );
  }

  @override
  Future<void> migrateLocalAccount(
    String email,
    String password, {
    EmailProof? emailProof,
  }) async {
    final id = MemberValidation.normalizeEmail(email);
    if (id == operatorEmail) {
      throw const MemberFailure('운영자는 공용 서버 로그인으로 접속해주세요.');
    }
    final raw = await store.read();
    if (raw == null) throw const MemberFailure('이 브라우저에 이전할 계정이 없어요.');
    final legacy = jsonDecode(raw) as Map<String, dynamic>;
    final credential = (legacy['credentials'] as Map)[id];
    final profileJson = (legacy['profiles'] as Map)[id];
    if (credential is! Map ||
        profileJson is! Map ||
        !await hasher.verify(password, Map<String, dynamic>.from(credential))) {
      throw const MemberFailure('기존 기기 계정의 이메일·비밀번호를 확인해주세요.');
    }
    final profile = MemberProfile.fromJson(
      Map<String, dynamic>.from(profileJson),
    );
    if (profile.isDemo || profile.id != id || profile.email != id) {
      throw const MemberFailure('일반 회원 계정만 이전할 수 있어요.');
    }
    final contentError = MemberValidation.nickname(profile.nickname) ??
        MemberValidation.profileContent(profile);
    if (contentError != null) throw MemberFailure(contentError);
    await _accept(
      await api.call('signup', {
        'email': profile.email,
        'nickname': profile.nickname,
        'password': password,
        'agreed': true,
        'profile': profile.toJson(),
        ..._proof(profile.email, emailProof),
      }),
      true,
    );
  }

  @override
  Future<void> importLocalOperations() async {
    if (!isOperator) throw const MemberFailure('운영자 권한이 필요해요.');
    final raw = await store.read();
    if (raw == null) throw const MemberFailure('이 브라우저에 가져올 기존 데이터가 없어요.');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final legacy = OperationsData.fromJson(
      Map<String, dynamic>.from(json['operations'] as Map),
    );
    await _write({
      'kind': 'import-operations',
      'version': _operationsVersion,
      'operations': legacy.toJson(),
    });
  }

  @override
  Future<void> login(String email, String password, bool remember) async {
    final emailError = MemberValidation.email(email);
    if (emailError != null) throw MemberFailure(emailError, field: 'email');
    if (InputLimits.exceeds(password, InputLimits.password)) {
      throw const MemberFailure('비밀번호는 128자 이내로 입력해주세요.', field: 'password');
    }
    await _accept(
      await api.call('login', {
        'email': email,
        'password': password,
        'remember': remember,
      }),
      remember && MemberValidation.normalizeEmail(email) != operatorEmail,
    );
  }

  @override
  Future<void> loginOperator(String password) =>
      login(operatorEmail, password, false);
  @override
  Future<void> useDemo(String id) async {
    final persona = MemberRepository.demoProfiles
        .where((p) => p.id == id)
        .firstOrNull;
    if (persona == null) throw const MemberFailure('데모 계정을 선택해주세요.');
    _selectedDemoPersonaId = id;
    if (_token != null) await logout();
    // A shared DEMO visit gets its own server account, token, operations
    // workspace and seeded example groups. No password or personal email is
    // required; the server forces the DEMO role and permissions.
    await _accept(
      await api.call('demo-start', {'profile': persona.toJson()}),
      true,
    );
  }

  Future<void> _write(Map<String, dynamic> data) async {
    if (_token == null || _demo) throw const MemberFailure('공용 서버 로그인이 필요해요.');
    _apply(await api.call('write', data, token: _token));
  }

  @override
  Future<void> save(MemberProfile p) async {
    if (_demo) {
      await super.save(p);
      return;
    }
    if (p.id != current?.id) {
      throw const MemberFailure('로그인한 계정이 바뀌었어요. 다시 열어주세요.');
    }
    final contentError = MemberValidation.nickname(p.nickname) ??
        MemberValidation.profileContent(p);
    if (contentError != null) throw MemberFailure(contentError);
    await _write({
      'kind': 'profile',
      'owner': p.id,
      'version': _versions[p.id],
      'profile': p.toJson(),
    });
  }

  @override
  Future<void> saveManagedProfile(MemberProfile p) async {
    final contentError = MemberValidation.nickname(p.nickname) ??
        MemberValidation.profileContent(p);
    if (contentError != null) throw MemberFailure(contentError);
    await _write({
      'kind': 'profile',
      'owner': p.id,
      'version': _versions[p.id],
      'profile': p.toJson(),
      'preserveEvents': true,
    });
  }
  @override
  Future<void> saveManagedEvent(String ownerId, WorkoutEvent event) => _write({
    'kind': 'event',
    'owner': ownerId,
    'version': _versions[ownerId],
    'item': event.toJson(),
  });
  @override
  Future<void> deleteManagedEvent(String ownerId, String eventId) => _write({
    'kind': 'delete-event',
    'owner': ownerId,
    'version': _versions[ownerId],
    'id': eventId,
  });
  Future<void> _item(String kind, Map<String, Object?> item) =>
      _write({'kind': kind, 'version': _operationsVersion, 'item': item});
  Future<void> _remove(String kind, String id) => _write({
    'kind': kind,
    'version': _operationsVersion,
    'id': id,
    'remove': true,
  });
  @override
  Future<void> saveRanking(RankingEntry entry) =>
      _item('rankings', entry.toJson());
  @override
  Future<void> deleteRanking(String id) => _remove('rankings', id);
  @override
  Future<void> saveRecruitment(RecruitmentPreview post) =>
      _item('posts', post.toJson());
  @override
  Future<void> deleteRecruitment(String id) => _remove('posts', id);
  @override
  Future<void> refreshRankings() => _demo ? super.refreshRankings() : refresh();
  @override
  Future<void> saveSportRanking(SportRankingEntry entry) =>
      _item('sportRankings', entry.toJson());
  @override
  Future<void> deleteSportRanking(String id) => _remove('sportRankings', id);
  @override
  Future<void> publishRecruitment(
    RecruitmentInput input,
    RecruitmentDraft draft, {
    required String ownerId,
  }) async {
    if (_demo) {
      await super.publishRecruitment(input, draft, ownerId: ownerId);
      return;
    }
    if (current?.id != ownerId) throw const MemberFailure('계정을 다시 확인해주세요.');
    final issue = input.validate();
    if (issue != null) throw MemberFailure(issue);
    final data = input.toJson();
    data['start'] = input.start.toUtc().toIso8601String();
    data['end'] = input.end.toUtc().toIso8601String();
    await _action('publish', {'input': data, 'draft': draft.toJson()});
  }

  Future<void> _action(String action, Map<String, dynamic> data) async {
    if (_token == null || _demo) throw const MemberFailure('공용 계정 로그인이 필요해요.');
    _apply(await api.call(action, data, token: _token));
  }

  @override
  Future<void> deleteOwnRecruitment(String postId) async {
    if (_demo) return super.deleteOwnRecruitment(postId);
    await _action('delete-own-post', {'postId': postId});
  }

  @override
  Future<void> changeParticipation(String postId, bool join) async {
    if (_demo) return super.changeParticipation(postId, join);
    await _action('participate', {'postId': postId, 'join': join});
  }

  @override
  Future<void> requestMerge(MergeCandidate candidate, String terms) async {
    if (_demo) return super.requestMerge(candidate, terms);
    await _action('merge-request', {
      'postIds': candidate.posts.map((p) => p.id).toList(),
      'fingerprint': candidate.fingerprint,
      'terms': terms,
    });
  }

  @override
  Future<void> respondMerge(
    String requestId,
    int revision,
    String action, {
    String? terms,
  }) async {
    if (_demo) {
      return super.respondMerge(requestId, revision, action, terms: terms);
    }
    await _action('merge-respond', {
      'requestId': requestId,
      'revision': revision,
      'action': action,
      if (terms != null) 'terms': terms,
    });
  }

  @override
  Future<void> createWorkoutQrSession(WorkoutQrSession session) async {
    if (_demo) {
      await super.createWorkoutQrSession(session);
      return;
    }
    await _action('qr-issue', {'session': session.toJson()});
  }

  @override
  Future<void> simulateDemoQrAttendance(WorkoutQrSession session) async {
    if (_token == null || current?.isDemo != true || _current?.isDemo != true) {
      throw const MemberFailure('공용 서버 DEMO 계정에서만 사용할 수 있어요.');
    }
    if (session.hostId != current?.id) {
      throw const MemberFailure('본인 명의로 발급한 DEMO QR만 시뮬레이션할 수 있어요.');
    }
    await _action('qr-demo-confirm', {'session': session.toJson()});
  }

  @override
  Future<void> confirmWorkoutQrSession(WorkoutQrSession session) async {
    if (_demo) {
      await super.confirmWorkoutQrSession(session);
      return;
    }
    await _action('qr-confirm', {'session': session.toJson()});
  }

  @override
  Future<String> requestPasswordReset(String email) async =>
      (await api.call('reset-request', {'email': email}))['challengeId']
          as String;
  @override
  Future<void> resetPassword(
    String email,
    String challengeId,
    String code,
    String password,
  ) async {
    final error = MemberValidation.password(password);
    if (error != null) throw MemberFailure(error);
    await api.call('reset-complete', {
      'email': email,
      'challengeId': challengeId,
      'code': code,
      'password': password,
    });
    await sessionStore.write('{"token":null}');
    _token = null;
    ApiSession.token = null;
    _current = null;
    _selectedDemoPersonaId = null;
    sessionId = null;
    _operator = false;
    _members = [];
    _matches = [];
  }

  @override
  Future<void> logout() async {
    if (_demo) {
      await super.logout();
      _demo = false;
    } else if (_token != null) {
      try {
        await api.call('logout', {}, token: _token);
      } on SharedApiFailure catch (e) {
        if (e.code != 'SESSION_EXPIRED') rethrow;
      }
    }
    await sessionStore.write('{"token":null}');
    _token = null;
    ApiSession.token = null;
    _current = null;
    _selectedDemoPersonaId = null;
    sessionId = null;
    _operator = false;
    _members = [];
    _matches = [];
  }
}
