import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AppLanguageStorage {
  Future<String?> read();
  Future<void> write(String languageCode);
}

class PreferencesAppLanguageStorage implements AppLanguageStorage {
  static const key = 'exercise_assist_app_language_v1';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String languageCode) async {
    if (!await (await SharedPreferences.getInstance()).setString(
      key,
      languageCode,
    )) {
      throw StateError('Could not save the app language.');
    }
  }
}

class MemoryAppLanguageStorage implements AppLanguageStorage {
  MemoryAppLanguageStorage([this.value]);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String languageCode) async => value = languageCode;
}

/// A device preference shared by signed-out, regular and DEMO sessions.
class AppLanguageController extends ChangeNotifier {
  /// [initialCode] is used until the user picks a language. The released app
  /// starts in English (course requirement); tests keep the Korean source.
  AppLanguageController([AppLanguageStorage? storage, String initialCode = 'ko'])
    : _storage = storage ?? PreferencesAppLanguageStorage(),
      _locale = Locale(initialCode == 'en' ? 'en' : 'ko');
  final AppLanguageStorage _storage;
  Locale _locale;
  Locale get locale => _locale;
  bool _loaded = false;
  bool get loaded => _loaded;
  bool _saving = false;
  bool get saving => _saving;
  bool _disposed = false;
  Future<void>? _loadFuture;

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final code = await _storage.read();
      if (!_disposed && (code == 'ko' || code == 'en')) _locale = Locale(code!);
    } catch (_) {
      // Storage unavailability must not prevent login or discard user data.
    }
    if (_disposed) return;
    _loaded = true;
    notifyListeners();
  }

  Future<bool> select(String code) async {
    await load();
    if (_disposed || (code != 'ko' && code != 'en') || _saving) return false;
    if (code == _locale.languageCode) return true;
    _saving = true;
    notifyListeners();
    try {
      await _storage.write(code);
      if (_disposed) return false;
      _locale = Locale(code);
      return true;
    } catch (_) {
      return false;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class AppLanguageScope extends InheritedNotifier<AppLanguageController> {
  const AppLanguageScope({
    super.key,
    required AppLanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppLanguageController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLanguageScope>()!.notifier!;
}
