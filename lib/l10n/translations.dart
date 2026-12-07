// Source-language keys are restricted to presentation; never use translated
// values for persistence, routing, account identity or domain comparisons.
import 'english_catalog.dart';

const koreanTranslations = <String, String>{
  'Rankings&Teams': '랭킹·팀',
  'App language': '앱 언어',
  'AI settings': 'AI 설정',
  "You're offline": '인터넷 연결이 끊겼어요',
  'Back online.': '인터넷에 다시 연결됐어요.',
  'Saved data still works. AI, weather and maps need internet.':
      '저장된 데이터는 사용할 수 있어요. AI·날씨·지도는 인터넷이 필요해요.',
  'Check connection again': '연결 다시 확인',
};

const _additionalEnglish = <String, String>{
  // Final-check additions: AI errors, input limits and empty states.
  'AI 응답이 비어 있어요. 잠시 후 다시 시도해주세요.':
      'The AI sent an empty answer. Please try again.',
  'DeepSeek V4.1 Flash를 현재 사용할 수 없어요. 잠시 후 다시 시도해주세요.':
      'DeepSeek V4.1 Flash is not available right now. Please try again shortly.',
  '이 앱 빌드에 OpenRouter 키가 포함되지 않았어요. 담당자가 ai_keys.json을 설정해 APK를 다시 빌드해야 해요.':
      'This build has no OpenRouter key. The team needs to rebuild the APK with ai_keys.json.',
  'AI 응답 시간이 초과됐어요. 네트워크를 확인하고 다시 시도해주세요.':
      'The AI took too long to answer. Check your connection and try again.',
  '인터넷에 연결되어 있지 않거나 AI 서버에 연결할 수 없어요. 연결을 확인하고 다시 시도해주세요.':
      'No internet connection, or the AI server can\'t be reached. Check your connection and try again.',
  '요청 형식이 거부됐어요. 모델 요청 설정을 확인해주세요.':
      'The AI rejected the request. Please try again.',
  'OpenRouter API 키가 유효하지 않거나 권한이 없어요. 키 상태를 확인해주세요.':
      'The AI key in this build is invalid or not allowed. Please contact the team.',
  '일일 사용 한도 또는 크레딧 한도에 도달했어요. 담당자에게 사용량을 확인해주세요.':
      'The team\'s daily AI limit has been reached. Please try again later.',
  'DeepSeek 모델 ID를 찾을 수 없어요. 모델 설정을 확인해주세요.':
      'The DeepSeek model could not be found. Please contact the team.',
  'AI 응답 시간이 초과됐어요. 잠시 후 다시 시도해주세요.':
      'The AI took too long to answer. Please try again shortly.',
  '요청 내용이 너무 커요. 질문이나 첨부 이미지를 줄여주세요.':
      'The request is too large. Use a shorter question or a smaller photo.',
  '요청 속도 또는 일일 API 사용 한도에 도달했어요. 잠시 후 다시 시도해주세요.':
      'Too many AI requests right now. Wait a moment and try again.',
  'OpenRouter 또는 DeepSeek 제공자에 일시적인 장애가 발생했어요.':
      'The AI service is temporarily unavailable. Please try again shortly.',
  'AI 요청에 실패했어요. 잠시 후 다시 시도해주세요.':
      'The AI request failed. Please try again shortly.',
  'AI 응답을 해석할 수 없어요. 잠시 후 다시 시도해주세요.':
      'Could not read the AI answer. Please try again shortly.',
  'AI 응답을 기다리는 중 인터넷 연결이 끊겼어요. 질문은 그대로 있어요. 다시 연결되면 다시 시도를 눌러주세요.':
      'Connection lost while waiting for the AI. Your question is kept. Tap Try again when you are back online.',
  'AI가 사진을 읽는 중 인터넷 연결이 끊겼어요. 다시 연결되면 다시 시도를 눌러주세요.':
      'Connection lost while the AI was reading your photo. Tap Try again when you are back online.',
  'AI 모집글 생성 실패: {0}\n입력한 조건을 사용해 규칙 기반 초안을 만들었어요.':
      'AI post writing failed: {0}\nA rule-based draft was made from your inputs.',
  'AI 모집글 생성 중 예기치 않은 오류가 발생했어요: {0}\n규칙 기반 초안을 사용했어요.':
      'An unexpected AI error occurred: {0}\nA rule-based draft was used.',
  '이 앱 빌드에는 OpenRouter 키가 없어 규칙 기반 초안을 사용했어요.':
      'This build has no OpenRouter key, so a rule-based draft was used.',
  'OpenRouter 키가 없어 규칙 기반 병합 검토를 사용했어요.':
      'This build has no OpenRouter key, so a rule-based merge review was used.',
  'DeepSeek 응답의 병합 검토 형식이 올바르지 않아요.':
      'The AI merge review was not in the expected format.',
  'AI 병합 분석 실패: {0} 규칙 기반 결과를 표시했어요.':
      'AI merge analysis failed: {0} Showing the rule-based result.',
  'AI 병합 분석 중 오류({0})가 발생해 규칙 기반 결과를 표시했어요.':
      'An AI merge analysis error ({0}) occurred, so the rule-based result is shown.',
  'AI 분석에 실패했어요: {0}\n기본 매칭 점수 추천은 계속 사용할 수 있어요.':
      'AI analysis failed: {0}\nBasic match-score recommendations are still available.',
  '이메일은 {0}자 이내로 입력해주세요.':
      'Email must be {0} characters or fewer.',
  '닉네임은 2~{0}자로 입력해주세요.':
      'Nickname must be 2–{0} characters.',
  '비밀번호는 {0}자 이내로 입력해주세요.':
      'Password must be {0} characters or fewer.',
  '주 사용 장소':
      'Main place',
  '나이':
      'Age',
  '키':
      'Height',
  '프로필 항목':
      'Profile field',
  '{0} 입력은 최대 {1}자까지 가능해요.':
      '{0} can be up to {1} characters.',
  '운동 프로필 입력은 최대 {0}자까지 가능해요.':
      'Sport profile answers can be up to {0} characters.',
  '프로필 입력은 최대 {0}자까지 가능해요.':
      'Profile fields can be up to {0} characters.',
  '비밀번호가 너무 깁니다. 128자 이내로 입력해주세요.':
      'The password is too long. Use 128 characters or fewer.',
  '비밀번호는 128자 이내로 입력해주세요.':
      'Password must be 128 characters or fewer.',
  '장소명 또는 주소를 입력해주세요.':
      'Enter a place name or address.',
  '검색어는 {0}자 이내로 입력해주세요.':
      'Search text must be {0} characters or fewer.',
  '장소명은 1~{0}자로 입력해주세요.':
      'Place name must be 1–{0} characters.',
  '장소명은 {0}자 이내로 입력해주세요.':
      'Place name must be {0} characters or fewer.',
  '장소를 저장하지 못했어요. 입력을 확인한 뒤 다시 시도해주세요.':
      'Couldn\'t save the place. Check your input and try again.',
  '검색어를 입력해주세요.':
      'Please enter a search term.',
  '오늘도 함께,\n한 걸음.':
      'One more step,\ntogether today.',
  '아직 소속된 팀이 없어요.\n팀 탭에서 팀을 만들거나 가입을 신청해보세요.':
      'You\'re not on a team yet.\nCreate a team or apply to join one in the Team tab.',
  '받은 가입 신청이 없어요.\n내가 팀장인 팀에 신청이 도착하면 여기에 표시돼요.':
      'No join requests yet.\nRequests to teams you captain will appear here.',
  '내가 보낸 가입 신청이 없어요.\n팀 탭에서 관심 있는 팀에 가입을 신청해보세요.':
      'You haven\'t applied to any team.\nApply to a team you like in the Team tab.',
  '아직 등록된 랭킹이 없어요.\n집계 기준을 충족한 기록이 등록되면 표시돼요.':
      'No rankings yet.\nRecords that meet the ranking rules will appear here.',
  '\n참가한 회원이 있다면 참가도 취소됩니다.':
      '\nAny members who joined will also be removed.',
  '{0}경기 · {1}\n승률 {2}%':
      '{0} games · {1}\nWin rate {2}%',
  '카메라를 사용할 수 없어요. 앱의 카메라 권한을 허용한 뒤 다시 시도해주세요.\n{0}':
      'The camera is unavailable. Allow camera access for the app and try again.\n{0}',
  '로컬 시연 모드라 메일 대신 여기에 보여드려요.\n인증번호: {0}':
      'In local demo mode the code is shown here instead of being emailed.\nVerification code: {0}',
  '자주 가는 {0} 위치를\n입력해주세요.':
      'Enter the places\nwhere you usually play {0}.',
  '출처: Open-Meteo · CC BY 4.0\nhttps://open-meteo.com/':
      'Source: Open-Meteo · CC BY 4.0\nhttps://open-meteo.com/',
  '출처: Open-Meteo · CC BY 4.0 · https://open-meteo.com/\n지역 좌표: 기상청 (2026.10). 현재 위치 사용 시 기기 좌표가 Open-Meteo로 전송돼요.':
      'Source: Open-Meteo · CC BY 4.0 · https://open-meteo.com/\nRegion coordinates: Korea Meteorological Administration (2026.10). When you use your current location, its coordinates are sent to Open-Meteo.',
  '앱 언어': 'App language',
  '언어를 저장하지 못했어요. 다시 시도해주세요.': 'Could not save the language. Please try again.',
  '{0}승 {1}패': '{0}W {1}L',
  '{0}승 {1}무 {2}패': '{0}W {1}D {2}L',
  '총 시간 {0}': 'Total time {0}',
  '운동 시간 {0}': 'Active time {0}',
  '앱 언어는 변경했지만 AI 응답 언어를 저장하지 못했어요. AI 설정에서 다시 시도해주세요.':
      'App language changed, but the AI reply language could not be saved. Please retry in AI settings.',
  '추가 사항이 없는 모임에도 상대 조건의 명시적 동의가 필요합니다.':
      'Groups without extra requirements must still explicitly accept the other group’s conditions.',
  '추가 사항이 없습니다. 정형 조건에 동의해주세요.':
      'No extra requirements. Please agree to the structured conditions.',
};

final _templates = [
  for (final entry in {...englishTranslations, ..._additionalEnglish}.entries)
    if (RegExp(r'\{\d+\}').hasMatch(entry.key))
      _TranslationTemplate(entry.key, entry.value),
]..sort((a, b) => b.specificity.compareTo(a.specificity));

class _TranslationTemplate {
  _TranslationTemplate(String source, this.target)
    : hasPrefix = !source.startsWith('{'),
      specificity = source.replaceAll(RegExp(r'\{\d+\}'), '').length,
      expression = RegExp('^${_templatePattern(source)}\$', dotAll: true);
  final int specificity;
  final bool hasPrefix;
  final String target;
  final RegExp expression;
}

String _templatePattern(String source) => source.splitMapJoin(
  RegExp(r'\{\d+\}'),
  onMatch: (match) {
    final suffix = source.substring(match.end);
    final numeric =
        RegExp(r'^(명|개|회|분|점|경기|년|월|일)').hasMatch(suffix) ||
        [
          '모집 {0}',
          '모집글 {0}',
          '내 장소 {0}',
          '내 팀 ({0})',
          '받은 신청 ({0})',
          '내 신청 ({0})',
        ].contains(source);
    return numeric ? r'([-+]?\d+(?:\.\d+)?)' : '(.*?)';
  },
  onNonMatch: RegExp.escape,
);

/// Exact entries and checked templates cover app-owned strings, including
/// repository errors. Unrecognized text (names and user posts) is preserved.
String translateEnglish(String source, [int depth = 0]) {
  final exact = _additionalEnglish[source] ?? englishTranslations[source];
  if (exact != null) return exact;
  if (depth >= 5 || !RegExp(r'[가-힣]').hasMatch(source)) return source;
  final prefixed = _translateTemplate(source, depth, prefixed: true);
  if (prefixed != null) return prefixed;
  final tier = RegExp(r'^(브론즈|실버|골드|마스터|챌린저) ([IV]+)$').firstMatch(source);
  if (tier != null) return '${englishTranslations[tier[1]]} ${tier[2]}';
  final exampleName = RegExp(r'^(코트|필드)(\d+)$').firstMatch(source);
  if (exampleName != null) {
    return '${englishTranslations[exampleName[1]]} ${exampleName[2]}';
  }
  // Translate independently composed values before broad suffix templates so
  // "Rank · Our team" cannot be mistaken for one interpolated team name.
  for (final separator in ['\n', ' · ', ': ', ', ', ',', ' / ', '/', '·']) {
    if (source.contains(separator)) {
      final pieces = source.split(separator);
      final translated = pieces
          .map((s) => translateEnglish(s, depth + 1))
          .toList();
      if (translated.asMap().entries.any((e) => e.value != pieces[e.key])) {
        return translated.join(separator);
      }
    }
  }
  return _translateTemplate(source, depth, prefixed: false) ?? source;
}

String? _translateTemplate(String source, int depth, {required bool prefixed}) {
  for (final template in _templates.where(
    (t) => (t.hasPrefix || t.specificity >= 10) == prefixed,
  )) {
    final match = template.expression.firstMatch(source);
    if (match == null) continue;
    return template.target.replaceAllMapped(RegExp(r'\{(\d+)\}'), (m) {
      final value = match.group(int.parse(m[1]!) + 1) ?? '';
      return value == source ? value : translateEnglish(value, depth + 1);
    });
  }
  return null;
}
