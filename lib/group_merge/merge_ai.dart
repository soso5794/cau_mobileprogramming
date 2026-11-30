import 'dart:convert';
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
            body: jsonEncode({'extras': extras, 'proposal': proposal}),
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
