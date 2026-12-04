import '../calendar/recruitment_calendar.dart';
import '../shared/local_samples.dart';
import 'email_verification.dart';
import '../group_merge/merge_model.dart';
import 'dart:convert';
import '../admin/admin_gateway.dart';
import '../admin/operations_data.dart';
import '../community/community_data.dart';
import '../recruitment/recruitment.dart';
import 'dart:math';
import '../calendar/workout_event.dart';
import '../ranking/ranking_data.dart';
import '../features/workout_qr_session.dart';
import '../features/mate_request.dart';
import '../features/workout_tier.dart';

import 'member_models.dart';
import 'member_store.dart';
import 'password_reset_service.dart';

MemberProfile _demoMate({
  required String id,
  required String nickname,
  required List<String> sports,
  required String region,
  required String times,
  required String purposes,
  required Map<String, Map<String, String>> answers,
  required int tierXp,
  String? bio,
  String? place,
}) => MemberProfile(
  id: id,
  email: '$id@demo.invalid',
  nickname: nickname,
  isDemo: true,
  onboarding: 'complete',
  sports: sports,
  common: {
    'region': region,
    'times': times,
    'purposes': purposes,
    if (bio != null) 'bio': bio,
    if (place != null) 'place': place,
  },
  answers: answers,
  tierExperiencePoints: tierXp,
);

class MemberRepository {
  MemberRepository({
    required this.store,
    PasswordHasher? hasher,
    PasswordResetService? passwordReset,
    AdminGateway? adminGateway,
  }) : hasher = hasher ?? PasswordHasher(),
       passwordReset = passwordReset ?? HttpPasswordResetService(),
       adminGateway = adminGateway ?? HttpAdminGateway();
  bool get emailVerified => false;
  Future<EmailChallenge> requestEmailVerification(
    String email, {
    bool forSignup = false,
  }) async {
    throw const MemberFailure('공용 서버 모드에서 사용할 수 있어요.');
  }

  Future<void> confirmEmailVerification(EmailProof proof) async {
    throw const MemberFailure('공용 서버 모드에서 사용할 수 있어요.');
  }

  bool get sharedMode => false;
  Future<void> refresh() async {}
  Future<void> migrateLocalAccount(
    String email,
    String password, {
    EmailProof? emailProof,
  }) async {
    throw const MemberFailure('공용 서버 모드에서 사용할 수 있어요.');
  }

  Future<void> importLocalOperations() async {
    throw const MemberFailure('공용 서버 모드에서 사용할 수 있어요.');
  }

  final AdminGateway adminGateway;
  String? _operatorToken;
  bool get isOperator => sessionId == operatorId && _operatorToken != null;
  OperationsData _operations = OperationsData();
  OperationsData get operations => _operations;
  List<MemberProfile> get managedMembers =>
      isOperator ? List.unmodifiable(_profiles.values) : const [];

  /// Local-device profiles plus built-in demo profiles for the matching prototype.
  /// Only public sport-preference fields are rendered by the matching screen.
  List<MemberProfile> get matchingProfiles {
    final all = <String, MemberProfile>{
      for (final p in MemberRepository.demoProfiles) p.id: p,
      for (final p in _profiles.values) p.id: p,
    };
    return List.unmodifiable(
      all.values.where((p) => p.onboarding == 'complete' && p.id != operatorId),
    );
  }

  final PasswordResetService passwordReset;
  final MemberStore store;
  final PasswordHasher hasher;
  Map<String, MemberProfile> _profiles = {};
  Map<String, Map<String, dynamic>> _credentials = {};
  String? sessionId;
  bool _remember = false;
  MemberProfile? get current => _profiles[sessionId];
  static final demoProfiles = [
    MemberProfile(
      id: 'demo-basketball',
      email: 'basketball@demo.invalid',
      nickname: '코트메이트',
      isDemo: true,
      onboarding: 'complete',
      tierExperiencePoints: 340,
      sports: const ['농구', '런닝'],
      favorites: const {'농구'},
      common: const {
        'region': '서울 동작구',
        'place': '학교 야외 코트',
        'times': '평일 저녁',
        'purposes': '경기·승부',
        'bio': '함께 패스하고 즐겁게 뛰어요.',
        'gender': '남성',
        'age': '23',
        'height': '180',
      },
      answers: const {
        '농구': {
          'frequency': '주 2회',
          'duration': '90분',
          'skill': '중급',
          'positions': '슈팅가드',
          'playerBackground': '없음',
        },
        '런닝': {
          'frequency': '주 2회',
          'duration': '40분',
          'pace': '6:00',
          'distance': '5km',
          'watch': '없음',
        },
      },
    ),
    MemberProfile(
      id: 'demo-running',
      email: 'running@demo.invalid',
      nickname: '새벽러너',
      isDemo: true,
      onboarding: 'complete',
      tierExperiencePoints: 95,
      sports: const ['런닝'],
      favorites: const {'런닝'},
      common: const {
        'region': '서울 송파구',
        'place': '석촌호수',
        'times': '주말 오전',
        'purposes': '친목·취미',
        'bio': '대화하며 천천히 달릴 친구를 찾아요.',
      },
      answers: const {
        '런닝': {
          'frequency': '주 3회',
          'duration': '40분',
          'pace': '7:00',
          'distance': '5km',
          'watch': 'Apple Watch',
        },
      },
    ),
    MemberProfile(
      id: 'demo-soccer',
      email: 'soccer@demo.invalid',
      nickname: '주말풋살',
      isDemo: true,
      onboarding: 'complete',
      tierExperiencePoints: 180,
      sports: const ['축구'],
      common: const {'region': '서울 마포구', 'times': '주말 오후', 'purposes': '연습·성장'},
      answers: const {
        '축구': {
          'frequency': '주 1회',
          'duration': '120분',
          'skill': '초급',
          'positions': '미드필더',
          'subPosition': '수비수',
          'foot': '오른발',
          'activityType': '풋살',
          'playerBackground': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-basketball-gwanak',
      nickname: '코트의 지휘자',
      sports: ['농구'],
      region: '서울 관악구',
      times: '주말 오후',
      purposes: '경기·승부,연습·성장',
      tierXp: 720,
      place: '낙성대 농구장',
      bio: '패스 중심으로 팀플레이하는 걸 좋아해요.',
      answers: {
        '농구': {
          'frequency': '주 3회',
          'duration': '90분',
          'skill': '중급',
          'positions': '포인트가드',
          'activityType': '5대5',
          'playerBackground': '학교 운동부',
        },
      },
    ),
    _demoMate(
      id: 'demo-basketball-incheon',
      nickname: '리바운드왕',
      sports: ['농구'],
      region: '인천 연수구',
      times: '평일 저녁',
      purposes: '친목·취미,건강·체력',
      tierXp: 145,
      place: '송도 센트럴파크 코트',
      bio: '초보도 편하게 같이 뛸 수 있는 분위기를 원해요.',
      answers: {
        '농구': {
          'frequency': '주 2회',
          'duration': '60분',
          'skill': '초급',
          'positions': '센터',
          'activityType': '3대3',
          'playerBackground': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-basketball-suwon',
      nickname: '스텝백',
      sports: ['농구'],
      region: '경기 수원시 영통구',
      times: '평일 저녁,주말 오전',
      purposes: '경기·승부',
      tierXp: 1520,
      place: '광교 호수공원 코트',
      bio: '빠른 템포의 5대5 경기를 선호해요.',
      answers: {
        '농구': {
          'frequency': '주 4회 이상',
          'duration': '120분',
          'skill': '상급',
          'positions': '슈팅가드',
          'activityType': '5대5',
          'playerBackground': '학교 운동부',
        },
      },
    ),
    _demoMate(
      id: 'demo-basketball-yongsan',
      nickname: '미드레인지',
      sports: ['농구'],
      region: '서울 용산구',
      times: '주말 오전',
      purposes: '건강·체력,친목·취미',
      tierXp: 460,
      place: '용산 가족공원',
      bio: '가볍게 운동하고 커피도 한잔해요.',
      answers: {
        '농구': {
          'frequency': '주 1회',
          'duration': '60분',
          'skill': '입문',
          'positions': '파워포워드',
          'activityType': '3대3',
          'playerBackground': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-basketball-seongnam',
      nickname: '코트 러너',
      sports: ['농구'],
      region: '경기 성남시 분당구',
      times: '평일 저녁',
      purposes: '연습·성장',
      tierXp: 260,
      place: '탄천 종합운동장 코트',
      bio: '기본기와 슈팅 연습을 함께하고 싶어요.',
      answers: {
        '농구': {
          'frequency': '주 2회',
          'duration': '90분',
          'skill': '중급',
          'positions': '스몰포워드',
          'activityType': '슈팅 연습',
          'playerBackground': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-running-seoul',
      nickname: '한강 페이스메이커',
      sports: ['런닝'],
      region: '서울 마포구',
      times: '평일 새벽,주말 오전',
      purposes: '기록·성장,건강·체력',
      tierXp: 1080,
      place: '여의도 한강공원',
      bio: '10km 페이스를 안정적으로 유지하는 게 목표예요.',
      answers: {
        '런닝': {
          'frequency': '주 4회 이상',
          'duration': '60분',
          'pace': '5:10',
          'distance': '10km',
          'watch': 'Garmin',
        },
      },
    ),
    _demoMate(
      id: 'demo-running-easy',
      nickname: '천천히 오래',
      sports: ['런닝'],
      region: '서울 동작구',
      times: '주말 오전',
      purposes: '친목·취미,건강·체력',
      tierXp: 65,
      place: '보라매공원',
      bio: '대화 가능한 편안한 페이스로 달리고 싶어요.',
      answers: {
        '런닝': {
          'frequency': '주 2회',
          'duration': '40분',
          'pace': '7:20',
          'distance': '5km',
          'watch': 'Galaxy Watch',
        },
      },
    ),
    _demoMate(
      id: 'demo-running-fast',
      nickname: '페이스 체이서',
      sports: ['런닝'],
      region: '서울 송파구',
      times: '평일 저녁',
      purposes: '기록·성장,경기·승부',
      tierXp: 2650,
      place: '올림픽공원',
      bio: '인터벌과 템포런을 함께할 메이트를 찾아요.',
      answers: {
        '런닝': {
          'frequency': '주 4회 이상',
          'duration': '60분',
          'pace': '4:35',
          'distance': '10km',
          'watch': 'Apple Watch',
        },
      },
    ),
    _demoMate(
      id: 'demo-running-incheon',
      nickname: '바다 러너',
      sports: ['런닝'],
      region: '인천 연수구',
      times: '주말 오후',
      purposes: '건강·체력',
      tierXp: 510,
      place: '송도 센트럴파크',
      bio: '5km 완주부터 차근차근 도전 중입니다.',
      answers: {
        '런닝': {
          'frequency': '주 1회',
          'duration': '30분',
          'pace': '8:00',
          'distance': '3km 이하',
          'watch': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-running-suwon',
      nickname: '롱런 메이커',
      sports: ['런닝'],
      region: '경기 수원시 영통구',
      times: '주말 오전,평일 저녁',
      purposes: '기록·성장',
      tierXp: 1950,
      place: '광교 호수공원',
      bio: '하프 마라톤 준비 중이에요.',
      answers: {
        '런닝': {
          'frequency': '주 3회',
          'duration': '120분',
          'pace': '5:45',
          'distance': '하프',
          'watch': 'Garmin',
        },
      },
    ),
    _demoMate(
      id: 'demo-soccer-goalkeeper',
      nickname: '최후방 수호자',
      sports: ['축구'],
      region: '서울 관악구',
      times: '주말 오후',
      purposes: '경기·승부,친목·취미',
      tierXp: 880,
      place: '관악 풋살파크',
      bio: '골키퍼입니다. 팀 밸런스를 중요하게 생각해요.',
      answers: {
        '축구': {
          'frequency': '주 2회',
          'duration': '120분',
          'skill': '중급',
          'positions': '골키퍼',
          'subPosition': '수비수',
          'foot': '오른발',
          'activityType': '풋살',
          'playerBackground': '학교 운동부',
        },
      },
    ),
    _demoMate(
      id: 'demo-soccer-forward',
      nickname: '침투하는 공격수',
      sports: ['축구'],
      region: '서울 동작구',
      times: '평일 저녁',
      purposes: '경기·승부,기록·성장',
      tierXp: 1730,
      place: '보라매 풋살장',
      bio: '빠른 패스와 침투 플레이를 선호해요.',
      answers: {
        '축구': {
          'frequency': '주 3회',
          'duration': '90분',
          'skill': '상급',
          'positions': '공격수',
          'subPosition': '미드필더',
          'foot': '양발',
          'activityType': '풋살',
          'playerBackground': '학교 운동부',
        },
      },
    ),
    _demoMate(
      id: 'demo-soccer-defender',
      nickname: '빌드업 수비수',
      sports: ['축구'],
      region: '경기 고양시 일산동구',
      times: '주말 오전',
      purposes: '연습·성장,건강·체력',
      tierXp: 315,
      place: '일산 종합운동장',
      bio: '수비 라인과 빌드업을 함께 맞춰보고 싶어요.',
      answers: {
        '축구': {
          'frequency': '주 2회',
          'duration': '120분',
          'skill': '초급',
          'positions': '수비수',
          'subPosition': '미드필더',
          'foot': '왼발',
          'activityType': '축구',
          'playerBackground': '없음',
        },
      },
    ),
    _demoMate(
      id: 'demo-soccer-midfield',
      nickname: '중원의 엔진',
      sports: ['축구'],
      region: '서울 마포구',
      times: '평일 저녁,주말 오후',
      purposes: '연습·성장,친목·취미',
      tierXp: 1240,
      place: '월드컵공원 풋살장',
      bio: '많이 뛰고 연결하는 미드필더예요.',
      answers: {
        '축구': {
          'frequency': '주 4회 이상',
          'duration': '120분',
          'skill': '중급',
          'positions': '미드필더',
          'subPosition': '수비수',
          'foot': '오른발',
          'activityType': '둘 다',
          'playerBackground': '없음',
        },
      },
    ),
  ];
  Future<void> restore() async {
    final raw = await store.read();
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['version'] != 1) {
      throw const FormatException('Unsupported member store version');
    }
    final profiles = (j['profiles'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, MemberProfile.fromJson(v as Map<String, dynamic>)),
    );
    final credentials = (j['credentials'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
    );
    final session = j['session'] as String?;
    if (session != null && !profiles.containsKey(session)) {
      throw const FormatException('Invalid session');
    }
    _profiles = profiles;
    _credentials = credentials;
    _operations = j['operations'] is Map
        ? OperationsData.fromJson(
            Map<String, dynamic>.from(j['operations'] as Map),
          )
        : OperationsData();
    _profiles = _profiles.map(
      (id, p) => MapEntry(
        id,
        p.copyWith(
          events: recruitmentCalendar(id, p.events, _operations.posts),
        ),
      ),
    );
    // Operator sessions are issued by the server and never restored from local data.
    sessionId = session == operatorId ? null : session;
    _remember = sessionId != null;
    _operatorToken = null;
  }

  Future<void> _commit(
    Map<String, MemberProfile> profiles,
    Map<String, Map<String, dynamic>> credentials,
    String? session,
    bool remember, {
    OperationsData? operations,
  }) async {
    final nextOperations = operations ?? _operations;
    profiles = profiles.map(
      (id, p) => MapEntry(
        id,
        p.copyWith(
          events: recruitmentCalendar(id, p.events, nextOperations.posts),
        ),
      ),
    );
    await store.write(
      jsonEncode({
        'version': 1,
        'profiles': profiles.map((k, v) => MapEntry(k, v.toJson())),
        'credentials': credentials,
        'session': remember && session != operatorId ? session : null,
        'operations': (operations ?? _operations).toJson(),
      }),
    );
    _profiles = profiles;
    _credentials = credentials;
    _operations = operations ?? _operations;
    sessionId = session;
    _remember = remember;
  }

  void _validateNickname(String nickname, {String? excluding}) {
    final error = MemberValidation.nickname(nickname);
    if (error != null) throw MemberFailure(error, field: 'nickname');
    if (_profiles.values.any(
      (p) =>
          p.id != excluding &&
          p.nickname.toLowerCase() == nickname.trim().toLowerCase(),
    )) {
      throw const MemberFailure('이미 사용 중인 닉네임입니다.', field: 'nickname');
    }
  }

  Future<void> checkSignupAvailability(String email, String nickname) async {
    final error = MemberValidation.email(email);
    if (error != null) throw MemberFailure(error, field: 'email');
    final normalized = MemberValidation.normalizeEmail(email);
    if (normalized == operatorEmail || normalized.endsWith('@demo.invalid')) {
      throw const MemberFailure('가입에 사용할 수 없는 이메일입니다.', field: 'email');
    }
    if (_profiles.containsKey(normalized)) {
      throw const MemberFailure(
        '이미 가입된 이메일입니다. 로그인 또는 비밀번호 재설정을 이용해주세요.',
        field: 'email',
      );
    }
    _validateNickname(nickname);
  }

  Future<void> signUp(
    String nickname,
    String email,
    String password,
    bool agreed, {
    EmailProof? emailProof,
  }) async {
    final normalized = MemberValidation.normalizeEmail(email);
    if (!agreed) {
      throw const MemberFailure('프로토타입 이용 안내를 확인해주세요.', field: 'agreement');
    }
    await checkSignupAvailability(email, nickname);
    final error =
        MemberValidation.email(email) ?? MemberValidation.password(password);
    if (error != null) throw MemberFailure(error);
    final credential = await hasher.hash(password);
    final member = MemberProfile(
      id: normalized,
      email: normalized,
      nickname: nickname.trim(),
    );
    await _commit(
      {..._profiles, normalized: member},
      {..._credentials, normalized: credential},
      normalized,
      true,
    );
  }

  Future<void> login(String email, String password, bool remember) async {
    final id = MemberValidation.normalizeEmail(email);
    if (id == operatorEmail) {
      await loginOperator(password);
      return;
    }
    final credential = _credentials[id];
    if (credential == null || !await hasher.verify(password, credential)) {
      throw const MemberFailure('이메일 또는 비밀번호를 확인해주세요.', field: 'password');
    }
    await _commit(_profiles, _credentials, id, remember);
  }

  Future<void> useDemo(String id) async {
    final seed = demoProfiles.where((p) => p.id == id).firstOrNull;
    if (seed == null) throw const MemberFailure('데모 계정을 선택해주세요.');
    await _commit(
      {..._profiles, id: _profiles[id] ?? seed},
      _credentials,
      id,
      true,
    );
  }

  Future<void> save(MemberProfile p) async {
    if (sessionId != p.id) {
      throw const MemberFailure('로그인한 계정이 바뀌었어요. 다시 열어주세요.');
    }
    _validateNickname(p.nickname, excluding: p.id);
    await _commit({..._profiles, p.id: p}, _credentials, sessionId, _remember);
  }

  String _resetAccount(String email) {
    final id = MemberValidation.normalizeEmail(email);
    final error = MemberValidation.email(email);
    if (error != null) throw MemberFailure(error);
    if (!_credentials.containsKey(id) || _profiles[id]?.isDemo != false) {
      throw const MemberFailure(
        '이 기기에 저장된 계정을 찾지 못했어요. 가입했던 브라우저·기기에서 시도해주세요.',
      );
    }
    return id;
  }

  Future<String> requestPasswordReset(String email) async =>
      passwordReset.request(_resetAccount(email));

  Future<void> resetPassword(
    String email,
    String challengeId,
    String code,
    String password,
  ) async {
    final id = _resetAccount(email);
    final error = MemberValidation.password(password);
    if (error != null) throw MemberFailure(error);
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const MemberFailure('인증번호 6자리를 입력해주세요.');
    }
    // Prepare before consuming the one-time code. Never mutate on failed verification.
    final credential = await hasher.hash(password);
    await passwordReset.verify(id, challengeId, code);
    try {
      await _commit(_profiles, {..._credentials, id: credential}, null, false);
    } catch (_) {
      throw const MemberFailure(
        '비밀번호를 저장하지 못했어요. 기존 비밀번호는 유지돼요. 새 인증번호를 요청한 뒤 다시 시도해주세요.',
      );
    }
  }

  Future<void> loginOperator(String password) async {
    final token = await adminGateway.login(password);
    try {
      final profile =
          _profiles[operatorId] ??
          MemberProfile(
            id: operatorId,
            email: operatorEmail,
            nickname: '운영자',
            onboarding: 'deferred',
          );
      await _commit(
        {..._profiles, operatorId: profile},
        _credentials,
        operatorId,
        false,
      );
      _operatorToken = token;
    } catch (_) {
      try {
        await adminGateway.logout(token);
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> _authorizeOperator() async {
    final token = _operatorToken;
    if (!isOperator || token == null) {
      throw const MemberFailure('운영자 권한이 필요해요.');
    }
    await adminGateway.verify(token);
    if (!isOperator || _operatorToken != token) {
      throw const MemberFailure('운영자 계정이 바뀌었어요. 다시 로그인해주세요.');
    }
  }

  Future<void> saveManagedProfile(MemberProfile p) async {
    await _authorizeOperator();
    final original = _profiles[p.id];
    if (original == null ||
        original.email != p.email ||
        original.isDemo != p.isDemo) {
      throw const MemberFailure('회원 정보를 다시 확인해주세요.');
    }
    _validateNickname(p.nickname, excluding: p.id);
    await _commit(
      {
        ..._profiles,
        p.id: p.copyWith(
          events: original.events,
          verifiedSessionIds: original.verifiedSessionIds,
          tierExperiencePoints: original.tierExperiencePoints,
        ),
      },
      _credentials,
      sessionId,
      false,
      operations: _operations.changed('회원정보 수정', p.nickname),
    );
  }

  Future<void> saveManagedEvent(String ownerId, WorkoutEvent event) async {
    await _authorizeOperator();
    final p = _profiles[ownerId];
    if (p == null) throw const MemberFailure('회원을 찾지 못했어요.');
    final error = event.validate();
    if (error != null) throw MemberFailure(error);
    final events = [...p.events.where((e) => e.id != event.id), event]
      ..sort((a, b) => a.start.compareTo(b.start));
    await _commit(
      {..._profiles, ownerId: p.copyWith(events: events)},
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '일정 저장',
        '${p.nickname} · ${event.title}',
      ),
    );
  }

  Future<void> deleteManagedEvent(String ownerId, String eventId) async {
    await _authorizeOperator();
    final p = _profiles[ownerId];
    if (p == null) throw const MemberFailure('회원을 찾지 못했어요.');
    await _commit(
      {
        ..._profiles,
        ownerId: p.copyWith(
          events: p.events.where((e) => e.id != eventId).toList(),
        ),
      },
      _credentials,
      sessionId,
      false,
      operations: _operations.changed('일정 삭제', p.nickname),
    );
  }

  Future<void> createWorkoutQrSession(WorkoutQrSession session) async {
    final owner = current;
    if (owner == null || isOperator || owner.id != session.hostId) {
      throw const MemberFailure('회원 계정으로 로그인한 뒤 QR을 발급해주세요.');
    }
    final issue = session.validateForIssue();
    if (issue != null) throw MemberFailure(issue);
    if (session.attendeeIds.isNotEmpty) {
      throw const MemberFailure('새 QR에는 사전 출석자가 없어야 해요. 다시 발급해주세요.');
    }
    if (_operations.workoutSessions.any((e) => e.id == session.id)) {
      throw const MemberFailure('이미 사용 중인 운동 인증 ID예요. 다시 발급해주세요.');
    }

    // QR 발급은 세션 레코드만 생성한다. 이 시점에는 출석/이벤트/XP를
    // 절대로 저장하지 않는다. 첫 참가자의 서버 검증이 완료될 때 지급한다.
    final created = session.withAttendees(const []);
    final updatedSessions = [
      created,
      ..._operations.workoutSessions.where((e) => e.id != session.id),
    ];
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '운동 QR 발급',
        '${owner.nickname} · ${session.sport} · 참가 인증 대기',
        workoutSessions: updatedSessions,
      ),
    );
  }

  Future<void> simulateDemoQrAttendance(WorkoutQrSession session) async {
    throw const MemberFailure('공용 서버 DEMO 계정에서만 사용할 수 있는 시연 기능이에요.');
  }

  Future<void> confirmWorkoutQrSession(WorkoutQrSession session) async {
    final participant = current;
    if (participant == null || isOperator) {
      throw const MemberFailure('회원 계정으로 로그인한 뒤 인증해주세요.');
    }
    final issue = session.validateForQr();
    if (issue != null) throw MemberFailure(issue);
    if (session.isHostedBy(participant.id)) {
      throw const MemberFailure('본인이 발급한 QR은 다른 메이트가 스캔해야 해요.');
    }
    if (participant.verifiedSessionIds.contains(session.id)) {
      throw const MemberFailure('이미 인증한 운동이에요. 중복 기록은 저장하지 않았어요.');
    }

    final existing = _operations.workoutSessions
        .where((e) => e.id == session.id)
        .firstOrNull;
    if (existing == null) {
      throw const MemberFailure('발급 기록이 없는 QR이에요. 주최자에게 새 QR을 요청해주세요.');
    }
    final base = existing;
    if (base.attendeeIds.contains(participant.id)) {
      throw const MemberFailure('이미 출석 처리된 계정이에요.');
    }
    if (base.hostId != session.hostId && !session.isHostedBy(base.hostId)) {
      throw const MemberFailure('QR 주최자 정보가 일치하지 않아요.');
    }

    final event = _attendanceEvent(base);
    final earnedXp = WorkoutTier.xpForSession(base);
    final updatedProfiles = {..._profiles};
    updatedProfiles[participant.id] = participant.copyWith(
      events: [...participant.events.where((e) => e.id != event.id), event],
      verifiedSessionIds: {...participant.verifiedSessionIds, base.id},
      tierExperiencePoints: participant.tierExperiencePoints + earnedXp,
    );

    // 첫 참가 인증이 확인되는 순간에만 주최자에게도 1회 XP를 지급한다.
    // 과거 버전에서 이미 지급된 세션은 verifiedSessionIds로 중복 방지한다.
    final host = _profiles[base.hostId];
    final hostAlreadyVerified =
        host?.verifiedSessionIds.contains(base.id) ?? true;
    final attendees = <String>{...base.attendeeIds, participant.id};
    if (host != null && !hostAlreadyVerified) {
      updatedProfiles[host.id] = host.copyWith(
        events: [...host.events.where((e) => e.id != event.id), event],
        verifiedSessionIds: {...host.verifiedSessionIds, base.id},
        tierExperiencePoints: host.tierExperiencePoints + earnedXp,
      );
      attendees.add(host.id);
    } else if (hostAlreadyVerified) {
      attendees.add(base.hostId);
    }

    final updatedSessions = [
      base.withAttendees(attendees.toList()),
      ..._operations.workoutSessions.where((e) => e.id != base.id),
    ];
    await _commit(
      updatedProfiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        'QR 참가 인증 및 개인 티어 경험치 획득',
        '${participant.nickname} · ${base.sport} · 참가자 +$earnedXp XP${host != null && !hostAlreadyVerified ? ' · 주최자 +$earnedXp XP' : ''}',
        workoutSessions: updatedSessions,
      ),
    );
  }

  WorkoutEvent _attendanceEvent(WorkoutQrSession session) => WorkoutEvent(
    id: 'qr-event-${session.id}',
    title: '${session.sport} 운동 인증',
    sport: session.sport,
    start: session.matchAt,
    minutes: session.isRunning
        ? ((session.seconds ?? 3600) ~/ 60).clamp(10, 720).toInt()
        : 90,
    place: session.place,
    notes: session.isRunning
        ? 'QR 출석 인증 · ${session.resultLabel}'
        : 'QR 출석 인증 · ${session.teamName} ${session.resultLabel} ${session.opponentName}',
    completed: true,
  );

  Future<void> saveRanking(RankingEntry entry) async {
    await _authorizeOperator();
    final error = entry.validate();
    if (error != null) throw MemberFailure(error);
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '랭킹 저장',
        entry.name,
        rankings: [
          ..._operations.rankings.where((e) => e.id != entry.id),
          entry,
        ],
      ),
    );
  }

  Future<void> refreshRankings() async {
    final raw = await store.read();
    if (raw == null) return;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final operations = data['operations'];
    final updated = operations is Map
        ? OperationsData.fromJson(Map<String, dynamic>.from(operations))
        : OperationsData();
    _operations = updated;
  }

  Future<void> saveSportRanking(SportRankingEntry entry) async {
    await _authorizeOperator();
    final records = _operations.sportRankings;
    final existing = records.where((e) => e.id == entry.id);
    final nextOrder =
        records.fold<int>(0, (max, e) {
          final order = e.registrationOrder!;
          return order > max ? order : max;
        }) +
        1;
    entry = entry.withRegistrationOrder(
      existing.isEmpty ? nextOrder : existing.first.registrationOrder!,
    );
    final error = entry.validate();
    if (error != null) throw MemberFailure(error);
    final linkedIds = [
      ...entry.memberIds,
      if (entry.ownerId != null) entry.ownerId!,
    ];
    if (linkedIds.any(
      (id) =>
          id == operatorId ||
          (!_profiles.containsKey(id) && !demoProfiles.any((p) => p.id == id)),
    )) {
      throw const MemberFailure('연결할 회원을 다시 선택해주세요.');
    }
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '종목별 랭킹 저장',
        entry.name,
        sportRankings: [
          ..._operations.sportRankings.where((e) => e.id != entry.id),
          entry,
        ],
      ),
    );
  }

  Future<void> deleteSportRanking(String id) async {
    await _authorizeOperator();
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '종목별 랭킹 삭제',
        id,
        sportRankings: _operations.sportRankings
            .where((e) => e.id != id)
            .toList(),
      ),
    );
  }

  Future<void> deleteRanking(String id) async {
    await _authorizeOperator();
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '랭킹 삭제',
        id,
        rankings: _operations.rankings.where((e) => e.id != id).toList(),
      ),
    );
  }

  /// A member may create a new post, never overwrite an existing post.
  Future<void> publishRecruitment(
    RecruitmentInput input,
    RecruitmentDraft draft, {
    required String ownerId,
  }) async {
    final owner = current;
    if (owner == null ||
        owner.id != ownerId ||
        isOperator ||
        owner.id == operatorId) {
      throw const MemberFailure('회원 계정으로 다시 로그인해주세요.');
    }
    final issue = input.validate();
    if (issue != null) throw MemberFailure(issue);
    if (draft.conditions.length > 12 ||
        draft.conditions.any((c) => c.trim().isEmpty || c.length > 120)) {
      throw const MemberFailure('추가 조건을 확인해주세요.');
    }
    final random = Random.secure();
    final suffix = List.generate(
      12,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final post = RecruitmentPreview(
      id: 'member-$suffix',
      sport: input.sport,
      title: draft.title.trim(),
      time: input.schedule,
      place: input.place.trim(),
      condition: [
        input.intensity,
        ...input.fields.entries.map((e) => '${e.key}: ${e.value}'),
      ].join(' · '),
      people: '모집 ${input.minPeople}~${input.maxPeople}명',
      description: draft.body.trim(),
      equipment: '추가 조건 및 본문 참고',
      isDemo: false,
      authorId: owner.id,
      recruitmentInput: input,
      extraConditions: List.unmodifiable(draft.conditions),
    );
    final error = post.validate();
    if (error != null) throw MemberFailure(error);
    if (_operations.posts.any((p) => p.id == post.id)) {
      throw const MemberFailure('다시 등록해주세요.');
    }
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '회원 모집글 등록',
        post.title,
        posts: [post, ..._operations.posts],
      ),
    );
  }

  /// 로컬 시연 모드 전용: 앞으로 열릴 "예시 회원" 모집글이 하나도 없으면 새로 채운다.
  /// (지난 예시 글은 교체하고, 실제 회원·운영자 글은 건드리지 않는다)
  Future<void> ensureLocalSamplePosts(DateTime now) async {
    bool sample(RecruitmentPreview p) => p.id.startsWith(localSamplePrefix);
    final hasUpcoming = _operations.posts.any(
      (p) => sample(p) && (p.recruitmentInput?.start.isAfter(now) ?? false),
    );
    if (hasUpcoming) {
      // 앱 업데이트로 새 예시 글이 생겼으면 그 글만 추가 (이미 참가한 기존 예시 글은 유지)
      final have = {for (final p in _operations.posts) p.id};
      final missing = [
        for (final p in localSamplePosts(now))
          if (!have.contains(p.id)) p,
      ];
      if (missing.isEmpty) return;
      await _commit(
        _profiles,
        _credentials,
        sessionId,
        _remember,
        operations: _operations.changed(
          '예시 회원 모집 추가',
          '로컬 시연 데이터',
          posts: [..._operations.posts, ...missing],
        ),
      );
      return;
    }
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '예시 회원 모집 준비',
        '로컬 시연 데이터',
        posts: [
          ..._operations.posts.where((p) => !sample(p)),
          ...localSamplePosts(now),
        ],
      ),
    );
  }

  String _mergeMember() {
    final p = current;
    if (p == null || isOperator || p.id == operatorId) {
      throw const MemberFailure('회원 계정으로 로그인해주세요.');
    }
    return p.id;
  }

  /// Member deletion is separate from the operator management API.
  Future<void> deleteOwnRecruitment(String postId) async {
    final id = _mergeMember();
    final post = _operations.posts.where((p) => p.id == postId).firstOrNull;
    if (post == null ||
        post.isDemo ||
        post.recruitmentInput == null ||
        post.authorId != id ||
        post.merged) {
      throw const MemberFailure('본인이 작성한 병합 미확정 모집글만 삭제할 수 있어요.');
    }
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '회원 모집글 삭제',
        post.title,
        posts: _operations.posts.where((p) => p.id != postId).toList(),
        mergeRequests: _operations.mergeRequests
            .map(
              (r) => r.state == 'pending' && r.postIds.contains(postId)
                  ? r.update(state: 'expired')
                  : r,
            )
            .toList(),
      ),
    );
  }

  Future<void> changeParticipation(String postId, bool join) async {
    final id = _mergeMember();
    final post = _operations.posts.where((p) => p.id == postId).firstOrNull;
    final input = post?.recruitmentInput;
    if (post == null ||
        input == null ||
        post.authorId == null ||
        post.isDemo ||
        post.merged ||
        !input.start.isAfter(DateTime.now())) {
      throw const MemberFailure('참가 가능한 모집글이 아니에요.');
    }
    if (post.authorId == id) throw const MemberFailure('모집자는 기본 참가자예요.');
    final members = post.attendees.toSet();
    if (join) {
      if (members.contains(id)) return;
      if (members.length >= input.maxPeople) {
        throw const MemberFailure('모집 인원이 가득 찼어요.');
      }
      members.add(id);
    } else {
      if (!members.remove(id)) return;
    }
    final updated = RecruitmentPreview.fromJson(
      Map<String, dynamic>.from(post.toJson())
        ..['participantIds'] = members.toList(),
    );
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        join ? '운동 참가' : '운동 참가 취소',
        post.title,
        posts: _operations.posts
            .map((p) => p.id == postId ? updated : p)
            .toList(),
        mergeRequests: _operations.mergeRequests
            .map(
              (r) => r.state == 'pending' && r.postIds.contains(postId)
                  ? r.update(state: 'expired')
                  : r,
            )
            .toList(),
      ),
    );
  }

  Future<void> requestMerge(MergeCandidate candidate, String terms) async {
    final id = _mergeMember();
    final posts = <RecruitmentPreview>[];
    for (final source in candidate.posts) {
      final p = _operations.posts.where((p) => p.id == source.id).firstOrNull;
      if (p == null) throw const MemberFailure('모집글이 변경되었어요. 다시 확인해주세요.');
      posts.add(p);
    }
    final fresh = assessGroups(posts);
    if (posts.first.authorId != id ||
        fresh == null ||
        fresh.fingerprint != candidate.fingerprint ||
        hasConfirmedOverlap(fresh, _operations.posts)) {
      throw const MemberFailure('병합 조건이 변경되었어요. 다시 검색해주세요.');
    }
    if (terms.length > 1000 ||
        (fresh.originalTerms.isNotEmpty && terms.trim().isEmpty)) {
      throw const MemberFailure('추가 조건을 1~1000자로 확인해주세요.');
    }
    final ids = posts.map((p) => p.id).toList();
    if (_operations.mergeRequests.any(
      (r) =>
          r.state == 'pending' &&
          r.postIds.toSet().containsAll(ids) &&
          r.postIds.length == ids.length &&
          r.currentCandidate(_operations.posts) != null,
    )) {
      throw const MemberFailure('같은 모임에 이미 진행 중인 요청이 있어요.');
    }
    final request = MergeRequest(
      id: 'merge-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      postIds: ids,
      fingerprint: fresh.fingerprint,
      initiator: id,
      requiredIds: fresh.members.toList(),
      approvedIds: [id],
      terms: terms.trim(),
    );
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '병합 요청',
        posts.first.title,
        mergeRequests: [request, ..._operations.mergeRequests],
      ),
    );
  }

  Future<void> respondMerge(
    String requestId,
    int revision,
    String action, {
    String? terms,
  }) async {
    final id = _mergeMember();
    final request = _operations.mergeRequests
        .where((r) => r.id == requestId)
        .firstOrNull;
    if (request == null ||
        request.state != 'pending' ||
        request.revision != revision ||
        !request.requiredIds.contains(id)) {
      throw const MemberFailure('현재 계정에서 응답할 수 없는 요청이에요.');
    }
    final candidate = request.currentCandidate(_operations.posts);
    if (candidate == null) throw const MemberFailure('인원 또는 모집 조건이 변경된 요청이에요.');
    var next = request;
    var posts = _operations.posts;
    if (action == 'reject') {
      next = request.update(state: 'rejected');
    } else if (action == 'counter') {
      if (!candidate.posts.any((p) => p.authorId == id) ||
          terms == null ||
          terms.trim().isEmpty ||
          terms.length > 1000) {
        throw const MemberFailure('모집자만 1~1000자의 수정 조건을 제안할 수 있어요.');
      }
      next = request.update(
        terms: terms.trim(),
        revision: revision + 1,
        approvedIds: [id],
      );
    } else if (action == 'accept') {
      final approvals = {...request.approvedIds, id};
      next = request.update(approvedIds: approvals.toList());
      if (approvals.containsAll(request.requiredIds)) {
        final i = candidate.input;
        final mergedInput = RecruitmentInput(
          sport: i.sport,
          start: i.start,
          end: i.end,
          place: i.place,
          minPeople: i.minPeople,
          maxPeople: i.maxPeople,
          intensity: i.intensity,
          fields: i.fields,
          details: request.terms,
          allowMerge: false,
          location: i.location,
        );
        final merged = RecruitmentPreview(
          id: 'merged-${request.id}',
          sport: i.sport,
          title: '${i.sport} 병합 확정 모임',
          time: i.schedule,
          place: i.place,
          condition: [
            i.intensity,
            ...i.fields.entries.map((e) => '${e.key}: ${e.value}'),
          ].join(' · '),
          people: '${candidate.members.length}/${i.maxPeople}명',
          description: request.terms.isEmpty
              ? '모든 참가자가 병합 조건에 동의했습니다.'
              : request.terms,
          equipment: '합의한 조건 참고',
          isDemo: false,
          authorId: request.initiator,
          recruitmentInput: mergedInput,
          participantIds: candidate.members.toList(),
          merged: true,
        );
        final error = merged.validate();
        if (error != null) throw MemberFailure(error);
        posts = [
          merged,
          ...posts.where((p) => !request.postIds.contains(p.id)),
        ];
        next = next.update(state: 'completed');
      }
    } else {
      throw const MemberFailure('지원하지 않는 응답이에요.');
    }
    final requests = _operations.mergeRequests.map((r) {
      if (r.id == next.id) return next;
      if (next.state == 'completed' &&
          r.state == 'pending' &&
          (r.postIds.any(request.postIds.contains) ||
              r.currentCandidate(posts) == null)) {
        return r.update(state: 'expired');
      }
      return r;
    }).toList();
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '병합 응답: $action',
        request.id,
        posts: posts,
        mergeRequests: requests,
      ),
    );
  }

  Future<void> saveRecruitment(RecruitmentPreview post) async {
    await _authorizeOperator();
    if (post.isMemberPost ||
        _operations.posts.any((p) => p.id == post.id && p.isMemberPost)) {
      throw const MemberFailure('회원 모집글은 운영자 화면에서 수정할 수 없어요.');
    }
    final error = post.validate();
    if (error != null) throw MemberFailure(error);
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '모집글 저장',
        post.title,
        posts: [..._operations.posts.where((e) => e.id != post.id), post],
      ),
    );
  }

  Future<void> deleteRecruitment(String id) async {
    await _authorizeOperator();
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      false,
      operations: _operations.changed(
        '모집글 삭제',
        id,
        posts: _operations.posts.where((e) => e.id != id).toList(),
      ),
    );
  }


  /// Sends an invitation to a real member or, from a DEMO account, to a
  /// built-in sample profile. DEMO requests are explicitly simulated and do
  /// not contact real members.
  Future<void> requestMate(
    String recipientId,
    String sport,
    String message,
  ) async {
    final senderId = _mergeMember();
    final sender = current!;
    final recipient = matchingProfiles.where((p) => p.id == recipientId).firstOrNull;
    final demoSender = sender.isDemo;
    final demoRecipient = demoProfiles.any((p) => p.id == recipientId);
    if (recipient == null ||
        recipient.id == senderId ||
        (demoSender && (!recipient.isDemo || !demoRecipient)) ||
        (!demoSender && recipient.isDemo)) {
      throw MemberFailure(demoSender
          ? 'DEMO 계정은 시연용 프로필에게만 요청할 수 있어요.'
          : '실제 회원에게만 메이트 요청을 보낼 수 있어요.');
    }
    if (!sender.sports.contains(sport) || !recipient.sports.contains(sport)) {
      throw const MemberFailure('두 회원이 모두 선택한 운동 종목인지 확인해주세요.');
    }
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty || cleanMessage.length > 300) {
      throw const MemberFailure('초대 메시지는 1~300자로 입력해주세요.');
    }
    final active = _operations.mateRequests.any((request) =>
        request.sport == sport &&
        {request.senderId, request.recipientId}.containsAll({senderId, recipientId}) &&
        ['pending', 'accepted', 'schedule_proposed'].contains(request.status));
    if (active) throw const MemberFailure('이미 진행 중인 메이트 요청이 있어요.');

    final now = DateTime.now();
    final request = MateRequest(
      id: 'mate-${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      senderId: senderId,
      recipientId: recipientId,
      senderNickname: sender.nickname,
      recipientNickname: recipient.nickname,
      sport: sport,
      message: cleanMessage,
      status: 'pending',
      createdAt: now,
      updatedAt: now,
    );
    await _commit(
      _profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '메이트 초대 전송',
        '${recipient.nickname} · $sport',
        mateRequests: [request, ..._operations.mateRequests],
      ),
    );
  }

  /// Handles accept/reject, schedule proposals and confirmation. In a local
  /// DEMO session, demo-* actions explicitly simulate a sample member's reply;
  /// the event is saved only to the active DEMO profile.
  Future<void> respondMate(
    String requestId,
    String action, {
    DateTime? scheduledAt,
    String? place,
    int minutes = 60,
  }) async {
    final memberId = _mergeMember();
    final request = _operations.mateRequests
        .where((item) => item.id == requestId)
        .firstOrNull;
    if (request == null || !request.involves(memberId)) {
      throw const MemberFailure('현재 계정에서 확인할 수 없는 요청이에요.');
    }

    final now = DateTime.now();
    var next = request;
    final demoSession = current?.isDemo == true;
    final virtualPeerId = request.senderId == memberId
        ? request.recipientId
        : request.senderId;
    final hasVirtualPeer = demoProfiles.any((p) => p.id == virtualPeerId);
    if (action == 'demo-accept' || action == 'demo-reject') {
      if (!demoSession ||
          !hasVirtualPeer ||
          request.senderId != memberId ||
          request.status != 'pending') {
        throw const MemberFailure('이 DEMO 요청의 상대 응답을 시뮬레이션할 수 없어요.');
      }
      next = MateRequest(
        id: request.id,
        senderId: request.senderId,
        recipientId: request.recipientId,
        senderNickname: request.senderNickname,
        recipientNickname: request.recipientNickname,
        sport: request.sport,
        message: request.message,
        status: action == 'demo-accept' ? 'accepted' : 'rejected',
        createdAt: request.createdAt,
        updatedAt: now,
      );
    } else if (action == 'accept' || action == 'reject') {
      if (!request.isIncomingTo(memberId) || request.status != 'pending') {
        throw const MemberFailure('받은 대기 요청만 수락하거나 거절할 수 있어요.');
      }
      next = MateRequest(
        id: request.id,
        senderId: request.senderId,
        recipientId: request.recipientId,
        senderNickname: request.senderNickname,
        recipientNickname: request.recipientNickname,
        sport: request.sport,
        message: request.message,
        status: action == 'accept' ? 'accepted' : 'rejected',
        createdAt: request.createdAt,
        updatedAt: now,
      );
    } else if (action == 'propose') {
      if (!['accepted', 'schedule_proposed'].contains(request.status) ||
          scheduledAt == null ||
          scheduledAt.isBefore(now.add(const Duration(minutes: 5))) ||
          scheduledAt.isAfter(now.add(const Duration(days: 365))) ||
          place == null || place.trim().isEmpty || place.trim().length > 120 ||
          minutes < 10 || minutes > 720) {
        throw const MemberFailure('날짜·시간·장소·운동 시간을 확인해주세요.');
      }
      next = MateRequest(
        id: request.id,
        senderId: request.senderId,
        recipientId: request.recipientId,
        senderNickname: request.senderNickname,
        recipientNickname: request.recipientNickname,
        sport: request.sport,
        message: request.message,
        status: 'schedule_proposed',
        createdAt: request.createdAt,
        updatedAt: now,
        scheduledAt: scheduledAt,
        place: place.trim(),
        minutes: minutes,
        proposedBy: memberId,
      );
    } else if (action == 'confirm') {
      if (request.status != 'schedule_proposed' ||
          request.proposedBy == null || request.proposedBy == memberId ||
          !request.hasSchedule || request.scheduledAt!.isBefore(now)) {
        throw const MemberFailure('상대방이 제안한 유효한 일정을 확인할 수 없어요.');
      }
      next = MateRequest(
        id: request.id,
        senderId: request.senderId,
        recipientId: request.recipientId,
        senderNickname: request.senderNickname,
        recipientNickname: request.recipientNickname,
        sport: request.sport,
        message: request.message,
        status: 'confirmed',
        createdAt: request.createdAt,
        updatedAt: now,
        scheduledAt: request.scheduledAt,
        place: request.place,
        minutes: request.minutes,
        proposedBy: request.proposedBy,
      );
    } else if (action == 'demo-confirm') {
      if (!demoSession ||
          !hasVirtualPeer ||
          request.senderId != memberId ||
          request.status != 'schedule_proposed' ||
          request.proposedBy != memberId ||
          !request.hasSchedule ||
          request.scheduledAt!.isBefore(now)) {
        throw const MemberFailure('이 DEMO 일정의 상대 확정을 시뮬레이션할 수 없어요.');
      }
      next = MateRequest(
        id: request.id,
        senderId: request.senderId,
        recipientId: request.recipientId,
        senderNickname: request.senderNickname,
        recipientNickname: request.recipientNickname,
        sport: request.sport,
        message: request.message,
        status: 'confirmed',
        createdAt: request.createdAt,
        updatedAt: now,
        scheduledAt: request.scheduledAt,
        place: request.place,
        minutes: request.minutes,
        proposedBy: request.proposedBy,
      );
    } else {
      throw const MemberFailure('지원하지 않는 메이트 요청 작업이에요.');
    }

    final profiles = {..._profiles};
    if (next.status == 'confirmed' && next.scheduledAt != null) {
      final event = WorkoutEvent(
        id: 'mate-${next.id}',
        title: '${next.sport} 메이트 운동',
        sport: next.sport,
        start: next.scheduledAt!,
        minutes: next.minutes,
        place: next.place,
        notes: demoSession
            ? '${next.senderNickname} · ${next.recipientNickname} DEMO 시연 합의 일정'
            : '${next.senderNickname} · ${next.recipientNickname} 상호 합의 일정',
      );
      if (demoSession) {
        final profile = profiles[memberId];
        if (profile != null) {
          profiles[memberId] = profile.copyWith(
            events: [
              ...profile.events.where((item) => item.id != event.id),
              event,
            ]..sort((a, b) => a.start.compareTo(b.start)),
          );
        }
      } else {
        for (final id in [next.senderId, next.recipientId]) {
          final profile = profiles[id];
          if (profile == null || profile.isDemo) continue;
          profiles[id] = profile.copyWith(
            events: [
              ...profile.events.where((item) => item.id != event.id),
              event,
            ]..sort((a, b) => a.start.compareTo(b.start)),
          );
        }
      }
    }
    await _commit(
      profiles,
      _credentials,
      sessionId,
      _remember,
      operations: _operations.changed(
        '메이트 요청 상태 변경: $action',
        request.id,
        mateRequests: _operations.mateRequests
            .map((item) => item.id == request.id ? next : item)
            .toList(),
      ),
    );
  }

  Future<void> logout() async {
    final token = _operatorToken;
    await _commit(_profiles, _credentials, null, false);
    _operatorToken = null;
    if (token != null) {
      try {
        await adminGateway.logout(token);
      } catch (_) {}
    }
  }
}
