import 'dart:convert';
import '../ai/ai_settings.dart';
import '../ai/ai_gateway.dart';
import '../ai/openrouter_client.dart';
import '../shared/shared_api.dart';
import 'package:http/http.dart' as http;
import '../ai/plain_text.dart';

class MergeReview {
  const MergeReview(this.verdict, this.summary, this.conflicts, this.proposals);
  final String verdict, summary;
  final List<String> conflicts, proposals;
  factory MergeReview.fromJson(Map<String, dynamic> j) => MergeReview(
    j['verdict'] as String,
    plainAiText(j['summary'] as String),
    [for (final c in j['conflicts'] as List) plainAiText('$c')],
    [for (final p in j['proposals'] as List) plainAiText('$p')],
  );
}

class MergeAi {
  static Future<MergeReview> review(
    List<String> extras, {
    String proposal = '',
    http.Client? client,
    OpenRouterClient? openRouter,
    String model = defaultAiModel,
    bool english = false,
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
    // Local app: use the class DeepSeek key directly. Without a key or when
    // the provider fails, preserve the same deterministic rule-based review.
    if (client == null) {
      if (openRouter == null && !OpenRouterClient.isConfigured) {
        return _withFallbackNotice(
          localMergeReview(nonempty, proposal),
          'OpenRouter 키가 없어 규칙 기반 병합 검토를 사용했어요.',
        );
      }
      final ai = openRouter ?? OpenRouterClient();
      try {
        final reply = await ai.complete(
          model: model,
          maxTokens: 700,
          temperature: 0.2,
          messages: [
            {
              'role': 'system',
              'content': '너는 운동 모임 병합 조건 검토자야. 조건끼리 충돌하는지 확인하고 JSON만 반환해. summary·conflicts·proposals는 모두 ${english ? '영어(English)' : '한국어'}로 써. 형식: {"verdict":"compatible|needs_review|conflict","summary":"${english ? 'English' : '한국어'} 1~2문장","conflicts":["충돌 항목"],"proposals":["확인 제안"]}. 실제로 주어진 조건만 사용하고 추측하지 마. 모든 참가자가 최종 조건에 동의해야 병합할 수 있다고 안내해.',
            },
            {
              'role': 'user',
              'content': jsonEncode({'조건': nonempty, '제안': proposal}),
            },
          ],
        );
        final parsed = extractJsonObject(reply.text);
        final verdict = parsed?['verdict'];
        final summary = parsed?['summary'];
        final conflicts = parsed?['conflicts'];
        final proposals = parsed?['proposals'];
        if (verdict is! String ||
            !const {'compatible', 'needs_review', 'conflict'}.contains(verdict) ||
            summary is! String ||
            summary.trim().isEmpty) {
          throw const AiFailure('DeepSeek 응답의 병합 검토 형식이 올바르지 않아요.');
        }
        return MergeReview(
          verdict,
          summary.trim(),
          conflicts is List ? conflicts.whereType<String>().take(8).toList() : const [],
          proposals is List ? proposals.whereType<String>().take(8).toList() : const [],
        );
      } on AiFailure catch (error) {
        return _withFallbackNotice(
          localMergeReview(nonempty, proposal),
          'AI 병합 분석 실패: ${error.message} 규칙 기반 결과를 표시했어요.',
        );
      } catch (error) {
        return _withFallbackNotice(
          localMergeReview(nonempty, proposal),
          'AI 병합 분석 중 오류($error)가 발생해 규칙 기반 결과를 표시했어요.',
        );
      } finally {
        if (openRouter == null) ai.close();
      }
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

/// 규칙 기반 병합 검토: 서로 반대되는 표현이 다른 모임의 추가 조건에 함께 있으면 확인 필요로 표시한다.
MergeReview _withFallbackNotice(MergeReview base, String notice) => MergeReview(
  base.verdict,
  '$notice\n${base.summary}',
  base.conflicts,
  base.proposals,
);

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
        final clash = (extras[i].contains(a) && extras[j].contains(b)) ||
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
