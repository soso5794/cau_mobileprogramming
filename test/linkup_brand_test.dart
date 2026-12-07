import 'package:exercise_assist/design/linkup_brand.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:exercise_assist/shared/input_limits.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

void main() {
  testWidgets('startup uses centered horizontal Link UP branding', (tester) async {
    await tester.pumpWidget(const LinkUpStartup());
    await tester.pumpAndSettle();
    final brand = find.byKey(const Key('linkup-startup-brand'));
    final mark = find.descendant(of: brand, matching: find.byType(Image));
    final word = find.descendant(of: brand, matching: find.text('Link UP'));
    expect(mark, findsOneWidget);
    expect(word, findsOneWidget);
    expect(tester.getCenter(mark).dx, lessThan(tester.getCenter(word).dx));
    expect(tester.widget<Text>(word).style!.fontWeight, FontWeight.w500);
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, Colors.white);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login keeps language selection and existing entry points', (
    tester,
  ) async {
    await openApp(tester, makeApp());
    final brand = find.byKey(const Key('linkup-login-brand'));
    expect(brand, findsOneWidget);
    expect(find.descendant(of: brand, matching: find.text('Link UP')), findsOneWidget);
    expect(find.byKey(const Key('app-language-ko')), findsOneWidget);
    expect(find.byKey(const Key('app-language-en')), findsOneWidget);
    expect(find.byKey(const Key('login-email')), findsOneWidget);
    expect(find.byKey(const Key('login-password')), findsOneWidget);
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    for (final entry in {
      'login-email': InputLimits.email,
      'login-password': InputLimits.password,
    }.entries) {
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(Key(entry.key)),
          matching: find.byType(TextField),
        ),
      );
      expect(field.decoration?.counterText, '');
      expect(field.maxLength, entry.value);
      expect(field.maxLengthEnforcement, MaxLengthEnforcement.enforced);
    }
    expect(find.text('0/254'), findsNothing);
    expect(find.text('0/128'), findsNothing);
    expect(find.text('함께 뛰는 일상'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('English brand labels retain localization', () {
    const english = AppLocalizations(Locale('en'));
    expect(english.text('Link UP · 운동 인증'), 'Link UP · Workout attendance');
    expect(english.text('Link UP · 휴대폰 GPS'), 'Link UP · Phone GPS');
    expect(english.text('Link UP'), 'Link UP');
  });
}
