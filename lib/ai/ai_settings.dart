import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A free OpenRouter model the user can pick in AI settings.
class AiModelOption {
  const AiModelOption(this.id, this.label, this.description);
  final String id, label, description;
}

/// Free models only (the course requires free large multimodal models).
/// `openrouter/free` routes to any currently available free model and
/// automatically picks one that can read images when a photo is attached.
const aiModelOptions = [
  AiModelOption(
    'openrouter/free',
    'Free auto router',
    'Picks an available free model. Reads text and photos.',
  ),
  AiModelOption(
    'inclusionai/ling-3.0-flash-vl:free',
    'Ling 3.0 Flash VL (free)',
    'Fast free vision model for text and photos.',
  ),
];

const defaultAiModel = 'openrouter/free';

enum AiTone {
  friendly('Friendly buddy', 'Warm, casual and encouraging.'),
  coach('Strict coach', 'Direct, motivating, action first.'),
  expert('Sports scientist', 'Precise and explains the why.');

  const AiTone(this.label, this.description);
  final String label, description;
}

enum AiAnswerLength {
  short('Short', 'About 3–5 sentences or a short list.'),
  detailed('Detailed', 'Step-by-step plans with more detail.');

  const AiAnswerLength(this.label, this.description);
  final String label, description;
}

enum AiReplyLanguage {
  english('English'),
  korean('Korean');

  const AiReplyLanguage(this.label);
  final String label;
}

/// The user's AI preferences. Saved on the device and used by every AI screen.
@immutable
class AiSettings {
  const AiSettings({
    this.model = defaultAiModel,
    this.tone = AiTone.friendly,
    this.length = AiAnswerLength.short,
    this.language = AiReplyLanguage.english,
    this.personalize = true,
  });

  final String model;
  final AiTone tone;
  final AiAnswerLength length;
  final AiReplyLanguage language;

  /// Share my favourite sports with the AI for more personal answers.
  final bool personalize;

  AiModelOption get modelOption => aiModelOptions.firstWhere(
    (m) => m.id == model,
    orElse: () => aiModelOptions.first,
  );

  /// One line shown on AI screens so the user sees the remembered settings.
  String get summary =>
      '${modelOption.label} · ${tone.label} · ${length.label} · ${language.label}';

  AiSettings copyWith({
    String? model,
    AiTone? tone,
    AiAnswerLength? length,
    AiReplyLanguage? language,
    bool? personalize,
  }) => AiSettings(
    model: model ?? this.model,
    tone: tone ?? this.tone,
    length: length ?? this.length,
    language: language ?? this.language,
    personalize: personalize ?? this.personalize,
  );

  Map<String, dynamic> toJson() => {
    'model': model,
    'tone': tone.name,
    'length': length.name,
    'language': language.name,
    'personalize': personalize,
  };

  /// Unknown or broken values fall back to the defaults instead of crashing.
  factory AiSettings.fromJson(Map<String, dynamic> j) {
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    final model = j['model'];
    return AiSettings(
      model: aiModelOptions.any((m) => m.id == model)
          ? model as String
          : defaultAiModel,
      tone: pick(AiTone.values, j['tone'], AiTone.friendly),
      length: pick(AiAnswerLength.values, j['length'], AiAnswerLength.short),
      language: pick(
        AiReplyLanguage.values,
        j['language'],
        AiReplyLanguage.english,
      ),
      personalize: j['personalize'] is bool ? j['personalize'] as bool : true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AiSettings &&
      other.model == model &&
      other.tone == tone &&
      other.length == length &&
      other.language == language &&
      other.personalize == personalize;

  @override
  int get hashCode => Object.hash(model, tone, length, language, personalize);
}

/// Where AI settings are stored (device storage in the app, memory in tests).
abstract interface class AiSettingsStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class SharedPrefsAiSettingsStorage implements AiSettingsStorage {
  static const key = 'ai_settings_v1';
  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String value) async {
    if (!await (await SharedPreferences.getInstance()).setString(key, value)) {
      throw StateError('Could not save AI settings.');
    }
  }
}

class MemoryAiSettingsStorage implements AiSettingsStorage {
  MemoryAiSettingsStorage([this.value]);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
}

/// Loads, remembers and saves [AiSettings]. Screens listen to it.
class AiSettingsController extends ChangeNotifier {
  AiSettingsController([AiSettingsStorage? storage])
    : _storage = storage ?? SharedPrefsAiSettingsStorage();
  final AiSettingsStorage _storage;
  AiSettings _settings = const AiSettings();
  bool _loaded = false, _disposed = false;
  Future<void>? _loadFuture;
  AiSettings get settings => _settings;
  bool get loaded => _loaded;

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final raw = await _storage.read();
      if (raw != null && raw.isNotEmpty) {
        final data = jsonDecode(raw);
        if (data is Map) {
          _settings = AiSettings.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (_) {
      // Storage unavailable or corrupted: keep the defaults.
    }
    _loaded = true;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Returns false when the settings could not be saved on this device.
  Future<bool> save(AiSettings next) async {
    final previous = _settings;
    _settings = next;
    notifyListeners();
    try {
      await _storage.write(jsonEncode(next.toJson()));
      return true;
    } catch (_) {
      _settings = previous;
      if (!_disposed) notifyListeners();
      return false;
    }
  }
}
