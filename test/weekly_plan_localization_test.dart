import 'package:exercise_assist/features/ai_workout_planner.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart';
import 'support/weather_fixture.dart';

class _Weather implements WeatherService {
  @override
  Future<WeatherForecast> fetch(WeatherPlace place) async {
    final day = koreaNow();
    return WeatherForecast.fromJson(
      weatherFixture(at: DateTime.utc(day.year, day.month, day.day, -9)),
      place: place,
      fetchedAt: DateTime.now().toUtc(),
    );
  }

  @override
  void close() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader(AppTheme.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/AssistSans-$weight.otf'));
    }
    await fonts.load();
  });

  testWidgets(
    'weekly suggestions localize composed text and retain selections',
    (tester) async {
      final app = makeApp(weatherService: _Weather());
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final originalIds = app.members.profile!.events.map((e) => e.id).toSet();
      addTearDown(() {
        app.dispose();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Future<void> show(
        String language, {
        Size size = const Size(390, 844),
        double scale = 1,
        Brightness brightness = Brightness.light,
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: app,
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: AppTheme.light().copyWith(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const Scaffold(
                body: SingleChildScrollView(child: AiWorkoutPlannerCard()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final choices = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith(
              'weekly-plan-select-',
            ),
      );
      List<String> suggestionText() => tester
          .widgetList<Text>(
            find.descendant(of: choices, matching: find.byType(Text)),
          )
          .map((text) => text.data ?? '')
          .toList();

      await show('en');
      await keyTap(tester, 'weekly-plan-generate');
      expect(choices, findsWidgets);
      final english = suggestionText();
      expect(english.any((text) => text.contains('Boramae Park')), isTrue);
      expect(
        english.any((text) => text.contains(' min · Live weather ')),
        isTrue,
      );
      expect(
        english.join(' '),
        contains('location and preferred days considered'),
      );
      expect(
        english.any(
          (text) => RegExp(r'\((Mon|Tue|Wed|Thu|Fri|Sat|Sun)\)').hasMatch(text),
        ),
        isTrue,
      );
      expect(RegExp(r'[가-힣]').hasMatch(english.join(' ')), isFalse);

      final selectedKey = tester.widget<Semantics>(choices.first).key!;
      await tap(tester, find.byKey(selectedKey));
      await show('en', size: const Size(320, 850), scale: 2);
      expect(suggestionText(), english);
      expect(tester.takeException(), isNull);
      await show('en', size: const Size(844, 390), brightness: Brightness.dark);
      expect(suggestionText(), english);
      expect(tester.takeException(), isNull);

      await show('ko');
      final korean = suggestionText();
      expect(korean.any((text) => text.contains('보라매공원')), isTrue);
      expect(korean.any((text) => text.contains('분 · 실제 날씨 ')), isTrue);
      expect(korean.join(' '), contains('장소와 선호 요일 반영'));
      expect(
        tester.widget<Semantics>(find.byKey(selectedKey)).properties.selected,
        isTrue,
      );

      await show('en');
      expect(suggestionText(), english);
      await keyTap(tester, 'weekly-plan-save-selected');
      final saved = app.members.profile!.events.where(
        (e) => !originalIds.contains(e.id),
      );
      expect(saved, hasLength(1));
      expect(saved.single.place, '보라매공원');
      expect(saved.single.title, endsWith('맞춤 훈련'));
      expect(saved.single.notes, startsWith('실제 일주일간 예보'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
