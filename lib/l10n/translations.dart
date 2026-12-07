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
