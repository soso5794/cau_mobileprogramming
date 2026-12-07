import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'ai_gateway.dart';
import 'ai_settings.dart';

/// The answer text and the model that actually produced it.
class OpenRouterReply {
  const OpenRouterReply(this.text, this.model);
  final String text, model;
}

/// Calls OpenRouter's OpenAI-compatible Chat Completions API directly.
///
/// The key is injected at build time and never stored in the repository:
/// `flutter run --dart-define-from-file=ai_keys.json`
/// or package Android with `flutter build apk --release --dart-define-from-file=ai_keys.json`.
class OpenRouterClient {
  OpenRouterClient({
    http.Client? client,
    String? apiKey,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 45),
  }) : _client = client ?? http.Client(),
       _apiKey = (apiKey ?? configuredKey).trim(),
       endpoint =
           endpoint ??
           Uri.parse('https://openrouter.ai/api/v1/chat/completions');

  static const configuredKey = String.fromEnvironment('OPENROUTER_API_KEY');
  static bool get isConfigured => configuredKey.trim().isNotEmpty;

  final http.Client _client;
  final String _apiKey;
  final Uri endpoint;
  final Duration timeout;
  bool get hasKey => _apiKey.isNotEmpty;

  /// Text part of a multimodal user message.
  static Map<String, dynamic> textPart(String text) => {
    'type': 'text',
    'text': text,
  };

  /// Image part of a multimodal user message (sent as a base64 data URL).
  static Map<String, dynamic> imagePart(Uint8List bytes, String mimeType) => {
    'type': 'image_url',
    'image_url': {'url': 'data:$mimeType;base64,${base64Encode(bytes)}'},
  };

  /// Sends [messages] to [model]. DeepSeek is the default class model.
  /// If the provider returns an empty answer, retry once with a larger budget.
  Future<OpenRouterReply> complete({
    required String model,
    required List<Map<String, dynamic>> messages,
    int maxTokens = 1500,
    double temperature = 0.5,
  }) async {
    try {
      try {
        return await _send(model, messages, maxTokens, temperature);
      } on _EmptyAnswer {
        // Some reasoning models return no visible text. Retry DeepSeek once
        // with a larger output budget before surfacing the failure.
        try {
          return await _send(
            defaultAiModel,
            messages,
            maxTokens * 2,
            temperature,
          );
        } on _EmptyAnswer catch (retryError) {
          final reason = retryError.finishReason == null
              ? ''
              : ' (finish_reason: ${retryError.finishReason})';
          final reasoning = retryError.hasReasoning
              ? ' 모델이 추론 내용만 반환하고 최종 답변을 만들지 못했을 수 있어요.'
              : '';
          throw AiFailure(
            'AI 응답이 비어 있어요$reason.$reasoning 잠시 후 다시 시도해주세요.',
          );
        }
      }
    } on _ModelUnavailable {
      if (model == defaultAiModel) {
        throw const AiFailure(
          'DeepSeek V4.1 Flash를 현재 사용할 수 없어요. 잠시 후 다시 시도해주세요.',
        );
      }
      try {
        return await _send(defaultAiModel, messages, maxTokens, temperature);
      } on _ModelUnavailable {
        throw const AiFailure(
          'DeepSeek V4.1 Flash를 현재 사용할 수 없어요. 잠시 후 다시 시도해주세요.',
        );
      }
    }
  }

  Future<OpenRouterReply> _send(
    String model,
    List<Map<String, dynamic>> messages,
    int maxTokens,
    double temperature,
  ) async {
    if (!hasKey) {
      throw const AiFailure(
        '이 앱 빌드에 OpenRouter 키가 포함되지 않았어요. 담당자가 ai_keys.json을 설정해 APK를 다시 빌드해야 해요.',
      );
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_apiKey',
              'HTTP-Referer':
                  'https://github.com/soso5794/cau_mobileprogramming',
              'X-Title': 'Workout Assist',
            },
            body: jsonEncode({
              'model': model,
              'messages': messages,
              'max_tokens': maxTokens,
              'temperature': temperature,
              // Ask reasoning models to answer directly so hidden reasoning
              // cannot use up the token budget (models without it ignore this).
              'reasoning': {'effort': 'none', 'exclude': true},
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AiFailure(
        'AI 응답 시간이 초과됐어요. 네트워크를 확인하고 다시 시도해주세요.',
      );
    } catch (error) {
      final detail = error.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      final visibleDetail = detail.length > 180
          ? '${detail.substring(0, 180)}…'
          : detail;
      throw AiFailure(
        'OpenRouter 네트워크/브라우저 연결 오류: '
        '${visibleDetail.isEmpty ? '인터넷 연결을 확인해주세요.' : visibleDetail}',
      );
    }
    if (response.statusCode == 404 ||
        (response.statusCode == 400 &&
            utf8.decode(response.bodyBytes).toLowerCase().contains('model'))) {
      throw const _ModelUnavailable();
    }
    if (response.statusCode != 200) {
      final detail = _providerError(response.bodyBytes);
      final message = switch (response.statusCode) {
        400 => '요청 형식이 거부됐어요. 모델 요청 설정을 확인해주세요.',
        401 || 403 => 'OpenRouter API 키가 유효하지 않거나 권한이 없어요. 키 상태를 확인해주세요.',
        402 => '일일 사용 한도 또는 크레딧 한도에 도달했어요. 담당자에게 사용량을 확인해주세요.',
        404 => 'DeepSeek 모델 ID를 찾을 수 없어요. 모델 설정을 확인해주세요.',
        408 || 504 => 'AI 응답 시간이 초과됐어요. 잠시 후 다시 시도해주세요.',
        413 => '요청 내용이 너무 커요. 질문이나 첨부 이미지를 줄여주세요.',
        429 => '요청 속도 또는 일일 API 사용 한도에 도달했어요. 잠시 후 다시 시도해주세요.',
        >= 500 => 'OpenRouter 또는 DeepSeek 제공자에 일시적인 장애가 발생했어요.',
        _ => 'AI 요청에 실패했어요. 잠시 후 다시 시도해주세요.',
      };
      throw AiFailure(
        'OpenRouter 오류 ${response.statusCode}: $message'
        '${detail == null ? '' : '\n상세: $detail'}',
      );
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) throw const FormatException();
      final error = data['error'];
      if (error is Map) {
        final code = error['code'];
        if (code == 404) throw const _ModelUnavailable();
        final message = error['message'];
        final detail = message is String && message.trim().isNotEmpty
            ? message.trim().substring(0, message.trim().length.clamp(0, 220).toInt())
            : null;
        throw AiFailure(
          'OpenRouter 오류${code == null ? '' : ' ($code)'}: '
          '${detail ?? 'AI 제공자가 요청을 처리하지 못했어요.'}',
        );
      }
      final text = _replyText(data);
      if (text.isEmpty) {
        final choices = data['choices'];
        final firstChoice = choices is List && choices.isNotEmpty && choices.first is Map
            ? choices.first as Map
            : const <dynamic, dynamic>{};
        final rawMessage = firstChoice['message'];
        final message = rawMessage is Map ? rawMessage : const <dynamic, dynamic>{};
        final finishReason = firstChoice['finish_reason'];
        final hasReasoning = message['reasoning'] != null ||
            message['reasoning_details'] != null;
        throw _EmptyAnswer(
          finishReason: finishReason is String ? finishReason : null,
          hasReasoning: hasReasoning,
        );
      }
      final used = data['model'];
      return OpenRouterReply(
        text,
        used is String && used.isNotEmpty ? used : model,
      );
    } on AiFailure {
      rethrow;
    } on _ModelUnavailable {
      rethrow;
    } on _EmptyAnswer {
      rethrow;
    } catch (_) {
      throw const AiFailure('AI 응답을 해석할 수 없어요. 잠시 후 다시 시도해주세요.');
    }
  }

  static String? _providerError(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) return null;
      final error = decoded['error'];
      if (error is! Map) return null;
      final message = error['message'] ?? error['code'];
      if (message == null) return null;
      final text = message.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isEmpty) return null;
      return text.substring(0, text.length.clamp(0, 220).toInt());
    } catch (_) {
      return null;
    }
  }

  static String _replyText(Map<dynamic, dynamic> data) {
    final choices = data['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) return '';
    final message = (choices.first as Map)['message'];
    if (message is! Map) return '';
    final content = message['content'];
    if (content is String) return content.trim();
    if (content is List) {
      return content
          .whereType<Map<dynamic, dynamic>>()
          .where((p) => p['text'] is String)
          .map((p) => p['text'] as String)
          .join('\n')
          .trim();
    }
    return '';
  }

  void close() => _client.close();
}

class _ModelUnavailable implements Exception {
  const _ModelUnavailable();
}

class _EmptyAnswer implements Exception {
  const _EmptyAnswer({this.finishReason, this.hasReasoning = false});
  final String? finishReason;
  final bool hasReasoning;
}

/// Pulls the first JSON object out of a model answer
/// (models sometimes wrap JSON in ```json fences or add a sentence).
Map<String, dynamic>? extractJsonObject(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    final value = jsonDecode(text.substring(start, end + 1));
    return value is Map ? Map<String, dynamic>.from(value) : null;
  } catch (_) {
    return null;
  }
}
