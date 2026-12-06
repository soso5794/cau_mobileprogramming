import 'package:exercise_assist/community/sport_photo_strip.dart';
import 'package:exercise_assist/design/photo_cards.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('home and recruitment assets are distinct and bundled', () async {
    const sports = {'농구': 'basketball', '축구': 'soccer', '런닝': 'running'};
    for (final entry in sports.entries) {
      final standard = sportPhotoAsset(entry.key);
      final home = sportPhotoAsset(entry.key, variant: SportPhotoVariant.homeTile);
      final recruitment = sportPhotoAsset(entry.key, variant: SportPhotoVariant.recruitment);
      expect(standard, 'assets/sports/${entry.value}.jpg');
      expect(home, 'assets/sports/home_${entry.value}.jpg');
      expect(recruitment, 'assets/sports/recruitment_${entry.value}.jpg');
      for (final path in [standard!, home!, recruitment!]) {
        expect((await rootBundle.load(path)).lengthInBytes, greaterThan(0));
      }
    }
    expect(sportPhotoAsset('러닝', variant: SportPhotoVariant.homeTile),
        sportPhotoAsset('런닝', variant: SportPhotoVariant.homeTile));
    expect(sportPhotoAsset('등산', variant: SportPhotoVariant.recruitment), isNull);
  });

  test('main text theme uses restrained weights without changing brand color', () {
    final theme = AppTheme.light();
    expect(theme.textTheme.displayLarge?.fontWeight, FontWeight.w600);
    expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w600);
    expect(theme.textTheme.labelMedium?.fontWeight, FontWeight.w500);
    expect(theme.colorScheme.primary, const Color(0xFF111111));
  });

  testWidgets('compact selector is 76dp and remains selectable', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: Column(children: [SportPhotoStrip(
        sports: const ['농구', '런닝', '축구'],
        selected: null,
        onSelected: (sport) => selected = sport,
        keyPrefix: 'polish-sport',
        compact: true,
      )])),
    ));
    expect(tester.getSize(find.byType(SportPhotoStrip)).height, 76);
    await tester.tap(find.byKey(const Key('polish-sport-축구')));
    expect(selected, '축구');
    expect(tester.takeException(), isNull);
  });
}
