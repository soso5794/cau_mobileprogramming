import 'package:exercise_assist/l10n/app_language.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('language preference can be changed and restored', () async {
    final storage = MemoryAppLanguageStorage();
    final first = AppLanguageController(storage);
    await first.load();
    expect(first.locale.languageCode, 'ko');
    expect(await first.select('en'), isTrue);
    first.dispose();

    final restored = AppLanguageController(storage);
    await restored.load();
    expect(restored.locale.languageCode, 'en');
    expect(await restored.select('fr'), isFalse);
    expect(restored.locale.languageCode, 'en');
    restored.dispose();
  });

  test('English locale translates updated Korean app labels', () {
    const english = AppLocalizations(Locale('en'));
    expect(english.text('앱 언어'), 'App language');
    expect(english.text('다시 시도'), 'Try again');
    expect(english.text('AI settings'), 'AI settings');
    expect(english.text('회원 2명 · 일정 3개 · 모집글 4개'),
        '2 members · 3 events · 4 groups');
    expect(english.text('A user-written note'), 'A user-written note');
  });
}
