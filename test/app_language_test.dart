import 'package:exercise_assist/l10n/app_language.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:exercise_assist/l10n/english_catalog.dart';
import 'package:exercise_assist/l10n/language_switch.dart';
import 'package:exercise_assist/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:exercise_assist/routing/app_routes.dart';
import 'package:exercise_assist/ai/ai_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/member_test_support.dart';

class FailingLanguageStorage implements AppLanguageStorage {
  @override
  Future<String?> read() async => 'ko';
  @override
  Future<void> write(String code) async => throw StateError('disk full');
}

void main() {
  test(
    'device preference uses its own key and preserves account storage',
    () async {
      SharedPreferences.setMockInitialValues({
        PreferencesAppLanguageStorage.key: 'en',
        'exercise_assist_members_v1': 'preserved',
      });
      final controller = AppLanguageController();
      await controller.load();
      expect(controller.locale.languageCode, 'en');
      expect(await controller.select('ko'), isTrue);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(PreferencesAppLanguageStorage.key), 'ko');
      expect(preferences.getString('exercise_assist_members_v1'), 'preserved');
      controller.dispose();
      SharedPreferences.setMockInitialValues({});
    },
  );
  test('language defaults to Korean and survives a new controller', () async {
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

  test('failed persistence preserves the current language', () async {
    final controller = AppLanguageController(FailingLanguageStorage());
    await controller.load();
    expect(await controller.select('en'), isFalse);
    expect(controller.locale.languageCode, 'ko');
    expect(controller.saving, isFalse);
    controller.dispose();
  });

  test('translation templates retain every interpolation argument', () {
    final pattern = RegExp(r'\{\d+\}');
    for (final entry in englishTranslations.entries) {
      expect(
        RegExp(r'[가-힣]').hasMatch(entry.value),
        isFalse,
        reason: entry.key,
      );
      expect(
        pattern.allMatches(entry.value).map((m) => m[0]).toSet(),
        pattern.allMatches(entry.key).map((m) => m[0]).toSet(),
        reason: entry.key,
      );
    }
    const english = AppLocalizations(Locale('en'));
    expect(
      english.text('회원 2명 · 일정 3개 · 모집글 4개'),
      '2 members · 3 events · 4 groups',
    );
    expect(
      english.text('러닝 페이스 6:30 · 목표 거리 5km'),
      'Running pace 6:30 · Target distance 5km',
    );
    expect(english.text('A user-written note'), 'A user-written note');
    expect(english.text('평일 오전,주말 오후'), 'Weekday mornings,Weekend afternoons');
    expect(
      english.text('친목·취미,경기·승부'),
      'Social and leisure,Games and competition',
    );
    expect(english.text('코트2'), 'Court 2');
  });

  for (final viewport in [
    (const Size(450, 950), 1.0),
    (const Size(320, 850), 2.0),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets(
      'English covers main tabs and account, workout and community flows at $viewport',
      (tester) async {
        final app = makeApp();
        await app.members.initialize();
        await app.members.useDemo('demo-all-sports');
        final controller = AppLanguageController(
          MemoryAppLanguageStorage('en'),
        );
        await controller.load();
        addTearDown(controller.dispose);
        final router = await openApp(
          tester,
          app,
          language: controller,
          size: viewport.$1,
          scale: viewport.$2,
        );
        final leaks = <String>[];
        final layoutErrors = <String>[];
        final originalErrorHandler = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('RenderFlex')) {
            debugPrint(details.toString());
          }
          originalErrorHandler?.call(details);
        };
        addTearDown(() => FlutterError.onError = originalErrorHandler);
        for (final route in [
          AppRoutes.sports,
          AppRoutes.community,
          AppRoutes.mates,
          AppRoutes.map,
          AppRoutes.ranking,
          AppRoutes.me,
          AppRoutes.settings,
          AppRoutes.notifications,
          AppRoutes.notificationInbox,
          AppRoutes.editProfile,
          AppRoutes.runningRecords,
          AppRoutes.planPage,
          AppRoutes.analysisPage,
          AppRoutes.weatherPage,
          AppRoutes.aiPage,
          AppRoutes.teams,
          AppRoutes.recruitmentCreate('농구'),
          AppRoutes.locationsPath('농구'),
          AppRoutes.setupPath('농구'),
          '/community/posts/basketball-3v3',
          '/missing',
        ]) {
          router.go(route);
          await tester.pumpAndSettle();
          final error = tester.takeException();
          if (error != null) layoutErrors.add('$route: $error');
          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            final value = text.data ?? text.textSpan?.toPlainText() ?? '';
            if (RegExp(r'[가-힣]').hasMatch(value) &&
                !['한국어', '한국어 / English'].contains(value)) {
              leaks.add('$route: $value');
            }
          }
        }
        expect(leaks, isEmpty, reason: leaks.join('\n'));
        expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
        expect(app.members.profile!.sports, containsAll(['농구', '런닝', '축구']));
      },
    );
  }

  for (final viewport in [
    (const Size(390, 844), 1.0),
    (const Size(320, 850), 2.0),
  ]) {
    testWidgets('English covers public login and account flows at $viewport', (
      tester,
    ) async {
      final app = makeApp();
      final controller = AppLanguageController(MemoryAppLanguageStorage('en'));
      await controller.load();
      addTearDown(controller.dispose);
      final router = await openApp(
        tester,
        app,
        language: controller,
        size: viewport.$1,
        scale: viewport.$2,
      );
      final untranslated = <String>[];
      for (final route in [
        AppRoutes.login,
        AppRoutes.signup,
        AppRoutes.reset,
        AppRoutes.demo,
        AppRoutes.operatorLogin,
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
        for (final text in tester.widgetList<Text>(find.byType(Text))) {
          final value = text.data ?? '';
          if (RegExp(r'[가-힣]').hasMatch(value) && value != '한국어') {
            untranslated.add('$route: $value');
          }
        }
      }
      expect(untranslated, isEmpty, reason: untranslated.join('\n'));
    });
  }

  testWidgets('login switch translates the form without losing input', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    final controller = AppLanguageController(MemoryAppLanguageStorage());
    await controller.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: ExerciseAssistApp(language: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'kept@example.com',
    );
    await tester.tap(find.byKey(const Key('app-language-en')));
    await tester.pumpAndSettle();
    expect(find.text('Stay active together'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('함께 뛰는 일상'), findsNothing);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('login-email')))
          .controller!
          .text,
      'kept@example.com',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your password.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('app-language-ko')));
    await tester.pumpAndSettle();
    expect(find.text('함께 뛰는 일상'), findsOneWidget);
    expect(app.aiSettings.settings.language, AiReplyLanguage.korean);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    controller.dispose();
  });

  testWidgets(
    'settings switch preserves account and route, then logout keeps English',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-all-sports');
      final id = app.loginId;
      final controller = AppLanguageController(MemoryAppLanguageStorage());
      await controller.load();
      addTearDown(controller.dispose);
      final router = await openApp(
        tester,
        app,
        location: AppRoutes.settings,
        language: controller,
      );
      await tester.tap(find.byKey(const Key('app-language-en')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('App language'), findsOneWidget);
      expect(app.loginId, id);
      expect(app.appLanguageCode, 'en');
      expect(
        router.routeInformationProvider.value.uri.path,
        AppRoutes.settings,
      );
      expect(app.aiSettings.settings.language, AiReplyLanguage.english);
      expect(await app.logout(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsOneWidget);
      expect(controller.locale.languageCode, 'en');
    },
  );

  testWidgets('language control wraps at 320px with 200% text', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AppLanguageController(MemoryAppLanguageStorage());
    await controller.load();
    await tester.pumpWidget(
      AppLanguageScope(
        controller: controller,
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: LanguageSwitch(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('app-language-en')), findsOneWidget);
    controller.dispose();
  });
}
