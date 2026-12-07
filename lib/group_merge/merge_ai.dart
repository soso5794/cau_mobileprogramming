import 'dart:convert';
import '../shared/app_mode.dart';
import '../shared/shared_api.dart';
import 'package:http/http.dart' as http;

class MergeReview {
  const MergeReview(this.verdict, this.summary, this.conflicts, this.proposals);
  final String verdict, summary;
  final List<String> conflicts, proposals;
  factory MergeReview.fromJson(Map<String, dynamic> j) => MergeReview(
    j['verdict'] as String,
    j['summary'] as String,
    List<String>.from(j['conflicts'] as List),
    List<String>.from(j['proposals'] as List),
  );
}

class MergeAi {
  static Future<MergeReview> review(
    List<String> extras, {
    String proposal = '',
    http.Client? client,
    String? languageCode,
  }) async {
    final nonempty = extras.where((s) => s.trim().isNotEmpty).toList();
    if (proposal.isEmpty && nonempty.length <= 1) {
      return MergeReview(
        nonempty.isEmpty ? 'compatible' : 'needs_review',
        nonempty.isEmpty
            ? '추가 사항이 없습니다.'
            : '추가 사항이 없는 모임에도 상대 조건 수용 여부를 요청합니다.',
        const [],
        nonempty,
      );
    }
    // 로컬 모드: 서버 AI 대신 반대되는 조건(남/여, 있음/없음 등)을 규칙으로 찾는다.
    if (!useServer && client == null)
      return localMergeReview(nonempty, proposal);
    final url = const String.fromEnvironment('AI_BASE_URL').isNotEmpty
        ? Uri.parse(const String.fromEnvironment('AI_BASE_URL'))
        : accountBaseUrl();
    final c = client ?? http.Client();
    try {
      final r = await c
          .post(
            url.resolve('/api/group-merge/review'),
            headers: {
              'Content-Type': 'application/json',
              if (ApiSession.token != null)
                'Authorization': 'Bearer ${ApiSession.token}',
            },
            body: jsonEncode({
              'extras': extras,
              'proposal': proposal,
              if (languageCode != null) 'language': languageCode,
            }),
          )
          .timeout(const Duration(seconds: 55));
      if (r.statusCode != 200) {
        throw Exception('AI 분석에 실패했어요. 서버와 API 키를 확인하거나 직접 협의해주세요.');
      }
      return MergeReview.fromJson(
        Map<String, dynamic>.from(jsonDecode(utf8.decode(r.bodyBytes)) as Map),
      );
    } finally {
      if (client == null) c.close();
    }
  }
}

/// 규칙 기반 병합 검토: 서로 반대되는 표현이 다른 모임의 추가 조건에 함께 있으면 확인 필요로 표시한다.
MergeReview localMergeReview(List<String> extras, String proposal) {
  const opposites = [
    ('남자', '여자'),
    ('초보', '상급'),
    ('실내', '실외'),
    ('없음', '필요'),
    ('금지', '허용'),
    ('불가', '가능'),
    ('천천히', '빠르게'),
  ];
  final conflicts = <String>[];
  for (var i = 0; i < extras.length; i++) {
    for (var j = i + 1; j < extras.length; j++) {
      for (final (a, b) in opposites) {
        final clash =
            (extras[i].contains(a) && extras[j].contains(b)) ||
            (extras[i].contains(b) && extras[j].contains(a));
        if (clash) conflicts.add('"${extras[i]}" ↔ "${extras[j]}"');
      }
    }
  }
  final proposals = [
    if (proposal.trim().isNotEmpty) proposal.trim(),
    ...extras,
  ].take(3).toList();
  return MergeReview(
    conflicts.isEmpty ? 'needs_review' : 'conflict',
    conflicts.isEmpty
        ? '서로 부딪히는 조건은 보이지 않아요. 참가자 모두 추가 조건에 동의하면 병합할 수 있어요. (로컬 규칙 검토)'
        : '서로 반대되는 조건이 있어요. 한쪽 조건을 바꾸거나 직접 협의해주세요. (로컬 규칙 검토)',
    conflicts,
    proposals,
  );
}
