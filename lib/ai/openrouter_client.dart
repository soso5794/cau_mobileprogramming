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
/// `flutter run --dart-define=OPENROUTER_API_KEY=sk-or-...`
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

  /// Sends [messages] to [model]. If that model is unavailable, retries once
  /// with the free auto router so the feature keeps working.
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
        // Some free "thinking" models spend the whole budget on hidden
        // reasoning and return no text. Retry once via the free router
        // (which may pick another model) with a bigger budget.
        try {
          return await _send(
            defaultAiModel,
            messages,
            maxTokens * 2,
            temperature,
          );
        } on _EmptyAnswer {
          throw const AiFailure(
            'The AI sent an empty answer. Please try again.',
          );
        }
      }
    } on _ModelUnavailable {
      if (model == defaultAiModel) {
        throw const AiFailure(
          'No free AI model is available right now. Please try again in a few minutes.',
        );
      }
      try {
        return await _send(defaultAiModel, messages, maxTokens, temperature);
      } on _ModelUnavailable {
        throw const AiFailure(
          'No free AI model is available right now. Please try again in a few minutes.',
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
        'AI is not connected in this build. Ask the team for the APK built with an OpenRouter key.',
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
        'The AI took too long to answer. Check your connection and try again.',
      );
    } catch (_) {
      throw const AiFailure(
        'No internet connection. Turn on Wi-Fi or mobile data and try again.',
      );
    }
    if (response.statusCode == 404 ||
        (response.statusCode == 400 &&
            utf8.decode(response.bodyBytes).toLowerCase().contains('model'))) {
      throw const _ModelUnavailable();
    }
    if (response.statusCode != 200) {
      throw AiFailure(switch (response.statusCode) {
        401 || 403 =>
          'The AI key in this build is invalid or expired. Please contact the team.',
        402 => 'The AI account has no credit left. Please try again later.',
        408 || 504 => 'The AI took too long to answer. Please try again.',
        413 =>
          'The message or photo is too large. Try a shorter message or a smaller photo.',
        429 =>
          'Too many AI requests right now (free plan limit). Wait a minute and try again.',
        >= 500 =>
          'The AI service is temporarily unavailable. Please try again shortly.',
        _ => 'The AI could not answer this request. Please try again.',
      });
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) throw const FormatException();
      final error = data['error'];
      if (error is Map) {
        final code = error['code'];
        if (code == 404) throw const _ModelUnavailable();
        throw AiFailure(
          code == 429
              ? 'Too many AI requests right now (free plan limit). Wait a minute and try again.'
              : 'The AI service returned an error. Please try again.',
        );
      }
      final text = _replyText(data);
      if (text.isEmpty) throw const _EmptyAnswer();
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
      throw const AiFailure('Could not read the AI answer. Please try again.');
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
  const _EmptyAnswer();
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
