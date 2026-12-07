import 'dart:math';

import '../admin/admin_gateway.dart';
import '../ai/ai_gateway.dart';
import '../ai/ai_settings.dart';
import '../map/sport_place.dart';
import '../members/member_models.dart';
import '../members/password_reset_service.dart';
import '../recruitment/recruitment.dart';
import '../recruitment/recruitment_location.dart';

/// 서버 없이 동작하는 로컬 대체 구현 모음. (app_mode.dart의 useServer가 false일 때 사용)
/// 모두 기존 인터페이스를 그대로 구현해서, 화면 코드는 바꾸지 않아도 된다.

final _random = Random.secure();
String _token([int bytes = 16]) =>
    List.generate(bytes, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

// ───────────────────────── 비밀번호 재설정 ─────────────────────────

/// 메일 서버(SMTP) 대신 인증번호를 앱 화면에 바로 보여주는 시연용 재설정.
/// 규칙은 서버판과 같다: 6자리, 10분 만료, 한 번만 사용, 5회 틀리면 폐기.
class LocalPasswordResetService implements PasswordResetService {
  LocalPasswordResetService({DateTime Function()? clock}) : _now = clock ?? DateTime.now;
  final DateTime Function() _now;
  final _challenges = <String, _Challenge>{};

  /// 화면에 "메일 대신" 보여줄 인증번호. (로컬 시연 모드에서만 존재)
  String? codeFor(String challengeId) => _challenges[challengeId]?.code;

  @override
  Future<String> request(String accountId) async {
    _challenges.removeWhere((_, c) => c.account == accountId);
    final id = _token();
    _challenges[id] = _Challenge(
      account: accountId,
      code: _random.nextInt(1000000).toString().padLeft(6, '0'),
      expires: _now().add(const Duration(minutes: 10)),
    );
    return id;
  }

  @override
  Future<void> verify(String accountId, String challengeId, String code) async {
    final c = _challenges[challengeId];
    if (c == null || c.account != accountId || _now().isAfter(c.expires)) {
      _challenges.remove(challengeId);
      throw const MemberFailure('인증번호가 틀렸거나 만료·사용됐어요. 새 번호를 요청해주세요.');
    }
    if (c.code != code) {
      if (++c.failures >= 5) _challenges.remove(challengeId);
      throw const MemberFailure('인증번호가 틀렸거나 만료·사용됐어요. 새 번호를 요청해주세요.');
    }
    _challenges.remove(challengeId); // 한 번만 사용
  }

  @override
  void close() => _challenges.clear();
}

class _Challenge {
  _Challenge({required this.account, required this.code, required this.expires});
  final String account, code;
  final DateTime expires;
  int failures = 0;
}

// ───────────────────────── 운영자 로그인 ─────────────────────────

/// 운영자 서버 대신 앱 안에서 확인하는 시연용 운영자 로그인.
/// 비밀번호는 빌드할 때 --dart-define=OPERATOR_PASSWORD=... 로 바꿀 수 있다.
class LocalAdminGateway implements AdminGateway {
  LocalAdminGateway({String? password})
    : password = password ?? const String.fromEnvironment(
          'OPERATOR_PASSWORD',
          defaultValue: defaultPassword,
        );
  static const defaultPassword = 'assist-operator';
  final String password;
  final _tokens = <String, DateTime>{};

  @override
  Future<String> login(String input) async {
    if (!_sameText(input, password)) {
      throw const MemberFailure('운영자 비밀번호를 확인해주세요.');
    }
    final token = _token();
    _tokens[token] = DateTime.now().add(const Duration(hours: 8));
    return token;
  }

  @override
  Future<void> verify(String token) async {
    final expires = _tokens[token];
    if (expires == null || DateTime.now().isAfter(expires)) {
      _tokens.remove(token);
      throw const MemberFailure('운영자 로그인이 만료됐어요. 다시 로그인해주세요.');
    }
  }

  @override
  Future<void> logout(String token) async => _tokens.remove(token);

  @override
  void close() => _tokens.clear();

  // 글자 수가 같을 때 비교 시간을 일정하게 (서버판과 같은 습관)
  static bool _sameText(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

// ───────────────────────── AI 운동 도우미 ─────────────────────────

/// 원격 AI 대신 키워드 규칙으로 답하는 로컬 운동 코치. (서버·API 키 불필요)
class LocalAiGateway implements AiGateway {
  static const notice = '(로컬 시연 모드 · 규칙 기반 답변)';

  @override
  Future<String> answer(
    List<AiTurn> history, {
    AiRequestPurpose purpose = AiRequestPurpose.general,
    AiReplyLanguage? replyLanguage,
  }) async {
    final last = history.lastWhere((t) => t.fromUser, orElse: () => const AiTurn('', fromUser: true));
    return '${localCoachReply(last.text)}\n\n$notice';
  }

  @override
  void close() {}
}

/// 질문 키워드로 답을 고른다. 통증·부상은 항상 전문가 상담을 먼저 권한다.
String localCoachReply(String question) {
  final q = question.replaceAll(' ', '');
  bool has(List<String> words) => words.any(q.contains);
  if (has(['아파', '통증', '부상', '다쳤', '삐었', '붓'])) {
    return '통증이 있다면 운동을 멈추고 상태를 지켜보세요. 붓기·심한 통증·저림이 있거나 '
        '며칠이 지나도 나아지지 않으면 병원(정형외과·재활의학과) 진료를 먼저 받는 게 좋아요. '
        '회복 중에는 아프지 않은 범위의 가벼운 스트레칭과 걷기 정도만 권해요.';
  }
  if (has(['준비운동', '워밍업', '스트레칭', '몸풀'])) {
    return '운동 전 5~10분 준비운동 예시예요.\n'
        '1. 제자리 걷기·가벼운 조깅 3분으로 체온 올리기\n'
        '2. 팔·어깨 돌리기, 고관절 돌리기 각 10회\n'
        '3. 런지 워크·레그 스윙 등 움직이며 하는 스트레칭 2분\n'
        '4. 종목 동작을 천천히 연습(드리블·패스·짧은 가속)\n'
        '정적인 스트레칭은 운동이 끝난 뒤 하는 게 좋아요.';
  }
  if (has(['비', '날씨', '미세먼지', '더워', '추워', '바람'])) {
    return '야외 운동 전에는 날씨 탭에서 강수확률·기온·바람을 확인해보세요. '
        '비 예보가 있으면 시간을 옮기거나 실내 시설로 바꾸고, 추운 날은 준비운동을 평소보다 길게, '
        '더운 날은 한낮을 피하고 물을 자주 마시는 게 좋아요.';
  }
  if (has(['러닝', '달리', '마라톤', '페이스', '5km', '10km'])) {
    return '러닝은 "대화가 가능한 속도"로 시작하는 게 좋아요. 주 3회, 회당 20~30분부터 시작해서 '
        '매주 전체 거리를 10% 안쪽으로 늘려보세요. 하루는 천천히 길게, 하루는 짧은 인터벌'
        '(1분 빠르게 + 2분 천천히 × 5회)을 섞으면 기록이 꾸준히 좋아져요.';
  }
  if (has(['농구', '슛', '드리블', '레이업'])) {
    return '농구 연습 루틴 예시예요.\n'
        '1. 양손 드리블 5분(제자리 → 이동)\n'
        '2. 골밑 레이업 좌우 각 20회\n'
        '3. 자유투 거리 슛 30개, 성공률 기록\n'
        '4. 3대3 게임으로 마무리\n'
        '커뮤니티에서 같은 시간대 모집글을 찾아보면 함께할 사람을 구하기 쉬워요.';
  }
  if (has(['축구', '풋살', '패스', '킥'])) {
    return '축구·풋살은 짧은 패스와 첫 터치 연습이 실력을 빨리 올려줘요. '
        '2인 패스(인사이드) 5분, 콘 드리블 5분, 짧은 전력질주 6회를 하고 미니게임으로 마무리해보세요. '
        '경기 전에는 발목·햄스트링 준비운동을 꼭 해주세요.';
  }
  if (has(['다이어트', '체중', '살', '감량'])) {
    return '체중 관리는 운동과 식단을 함께 보는 게 좋아요. 주 3~4회 30분 이상 유산소(러닝·빠르게 걷기)에 '
        '주 2회 근력 운동을 더하고, 무리한 굶기보다 규칙적인 식사를 유지해보세요. '
        '내정보 캘린더에 운동 일정을 미리 넣어두면 꾸준히 하기 쉬워요.';
  }
  if (has(['계획', '루틴', '일정', '주간', '스케줄'])) {
    return '주간 계획 예시예요: 월 러닝 30분 / 수 관심 종목 연습 60분 / 금 휴식 또는 가벼운 스트레칭 / '
        '토 모임 경기. 강도가 높은 날 다음에는 가벼운 날을 두고, 일정은 내정보 캘린더에 저장해보세요.';
  }
  if (has(['근력', '근육', '헬스', '스쿼트', '푸시업'])) {
    return '맨몸 근력 루틴 예시예요: 스쿼트 15회 · 푸시업 10회 · 런지 좌우 10회 · 플랭크 30초를 '
        '3세트 반복하세요. 주 2~3회, 같은 부위는 하루 쉬고 하는 게 좋아요.';
  }
  return '좋은 질문이에요! 이 로컬 코치는 준비운동, 러닝, 농구, 축구, 날씨, 운동 계획, 근력, '
      '체중 관리에 대해 답할 수 있어요. 예: "러닝 준비운동 알려줘", "주간 운동 계획 짜줘"';
}

// ───────────────────────── AI 모집글 초안 ─────────────────────────

/// AI 서버 대신 입력값으로 모집글 초안을 만드는 로컬 템플릿.
RecruitmentDraft localRecruitmentDraft(RecruitmentInput input) {
  final start = RecruitmentInput.clock(input.start);
  final people = input.minPeople == input.maxPeople
      ? '${input.maxPeople}명'
      : '${input.minPeople}~${input.maxPeople}명';
  final title = '$start ${input.place} ${input.sport} $people 모집';
  final fields = input.fields.entries
      .where((e) => e.value.trim().isNotEmpty)
      .map((e) => '${e.key}: ${e.value}')
      .toList();
  final body = StringBuffer()
    ..writeln('${input.schedule}에 ${input.place}에서 ${input.sport} 함께하실 분을 찾아요!')
    ..writeln('인원은 $people, 운동 강도는 "${input.intensity}" 정도로 생각하고 있어요.');
  if (fields.isNotEmpty) body.writeln('${fields.join(', ')} 조건으로 진행해요.');
  if (input.details.trim().isNotEmpty) body.writeln(input.details.trim());
  body.write(input.allowMerge
      ? '인원이 부족하면 비슷한 모집과 합쳐서 진행할 수도 있어요. 편하게 참가 신청해주세요.'
      : '편하게 참가 신청해주세요.');
  final title60 = title.length > 60 ? title.substring(0, 60) : title;
  return RecruitmentDraft(title60, body.toString(), conditions: fields.take(12).toList());
}

// ───────────────────────── 장소 검색 ─────────────────────────

/// Geoapify 대신 앱 안의 장소 목록(운동 장소 + 주요 장소 더미)에서 찾는다.
List<RecruitmentLocation> localPlaceSearch(String query) {
  final q = query.replaceAll(' ', '').toLowerCase();
  if (q.isEmpty) return const [];
  final all = [
    for (final p in SportPlaces.everything)
      RecruitmentLocation(
        name: p.name,
        address: '서울 ${p.area} · ${p.kind}',
        latitude: p.latitude,
        longitude: p.longitude,
      ),
    ...localLandmarks,
  ];
  return [
    for (final l in all)
      if ('${l.name}${l.address}'.replaceAll(' ', '').toLowerCase().contains(q)) l,
  ].take(10).toList();
}

/// 검색용 더미 주요 장소. 좌표는 대략적인 위치다.
const localLandmarks = [
  RecruitmentLocation(name: '중앙대학교 서울캠퍼스', address: '서울 동작구 흑석로 84', latitude: 37.5045, longitude: 126.9572),
  RecruitmentLocation(name: '흑석역', address: '서울 동작구 흑석동', latitude: 37.5088, longitude: 126.9636),
  RecruitmentLocation(name: '노량진역', address: '서울 동작구 노량진동', latitude: 37.5142, longitude: 126.9425),
  RecruitmentLocation(name: '서울역', address: '서울 용산구 한강대로 405', latitude: 37.5547, longitude: 126.9707),
  RecruitmentLocation(name: '강남역', address: '서울 강남구 강남대로 396', latitude: 37.4979, longitude: 127.0276),
  RecruitmentLocation(name: '잠실역', address: '서울 송파구 올림픽로 265', latitude: 37.5133, longitude: 127.1001),
  RecruitmentLocation(name: '홍대입구역', address: '서울 마포구 양화로 160', latitude: 37.5572, longitude: 126.9245),
  RecruitmentLocation(name: '여의도역', address: '서울 영등포구 여의도동', latitude: 37.5215, longitude: 126.9243),
  RecruitmentLocation(name: '사당역', address: '서울 동작구 사당동', latitude: 37.4765, longitude: 126.9816),
  RecruitmentLocation(name: '신림역', address: '서울 관악구 신림동', latitude: 37.4842, longitude: 126.9297),
];
