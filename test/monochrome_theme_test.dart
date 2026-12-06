import 'package:exercise_assist/community/sport_photo_strip.dart';
import 'package:exercise_assist/models/sport_icons.dart';
import 'package:exercise_assist/design/photo_cards.dart';
import 'package:exercise_assist/ranking/ranking_widgets.dart';
import 'package:exercise_assist/ranking/ranking_data.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sport display order preserves interests and does not mutate input', () {
    final input = ['축구', '런닝', '농구'];
    expect(sportsInDisplayOrder(input), ['농구', '런닝', '축구']);
    expect(input, ['축구', '런닝', '농구']);
    expect(sportsInDisplayOrder(['축구', '러닝']), ['러닝', '축구']);
    expect(sportsInDisplayOrder(['런닝']), ['런닝']);
    expect(sportsInDisplayOrder([]), isEmpty);
    expect(sportsInDisplayOrder(['등산', '축구']), ['축구', '등산']);
  });

  test('brand and surface roles are neutral; semantic colors are unchanged', () {
    final theme = AppTheme.light();
    final scheme = theme.colorScheme;
    expect(theme.brightness, Brightness.light);
    expect(scheme.primary, const Color(0xFF111111));
    for (final color in [
      scheme.primary, scheme.secondary, scheme.primaryContainer,
      scheme.secondaryContainer, scheme.surface, scheme.onSurface,
      scheme.onSurfaceVariant, scheme.outline, scheme.outlineVariant,
      theme.scaffoldBackgroundColor,
    ]) {
      final rgb = color.toARGB32();
      expect((rgb >> 16) & 255, (rgb >> 8) & 255);
      expect((rgb >> 8) & 255, rgb & 255);
    }
    expect(scheme.tertiary, const Color(0xFFF97316));
    expect(sportColor('농구'), const Color(0xFFF97316));
    expect(sportColor('런닝'), const Color(0xFF2563EB));
    expect(sportColor('축구'), const Color(0xFF16A34A));
    expect(ScoreColors.good, const Color(0xFF22C55E));
    expect(ScoreColors.normal, const Color(0xFFF59E0B));
    expect(ScoreColors.bad, const Color(0xFFEF4444));
  });

  test('lime and sport selection remain distinct from the neutral brand', () {
    final theme = AppTheme.light();
    expect(theme.chipTheme.selectedColor, AppTheme.selectionLime);
    expect(theme.checkboxTheme.fillColor?.resolve({WidgetState.selected}), AppTheme.selectionLime);
    expect(sportSelectionColor('농구'), sportColor('농구'));
    expect(sportSelectionColor('축구'), sportColor('축구'));
    expect(sportSelectionColor('러닝'), sportColor('런닝'));
    expect(sportSelectionColor('3대3'), isNull);
    expect(sportSelectionColor('5km'), isNull);
    expect(sportSelectionColor('자유연습'), isNull);
    expect(filterSelectionColor('전체'), AppTheme.seed);
    expect(filterSelectionColor('전체 종목'), AppTheme.seed);
    expect(filterSelectionColor('5km'), isNull);
    for (final sport in ['농구', '축구', '러닝']) {
      expect(sportSelectionForeground(sportColor(sport)), Colors.white);
    }
    expect(sportSelectionForeground(AppTheme.selectionLime), Colors.black);
  });

  test('home basketball and shared soccer retain separate asset paths', () {
    expect(sportPhotoAsset('농구', variant: SportPhotoVariant.homeTile),
        'assets/sports/home_basketball.jpg');
    expect(sportPhotoAsset('축구'), 'assets/sports/soccer.jpg');
    expect(sportPhotoAsset('축구', variant: SportPhotoVariant.recruitment),
        'assets/sports/recruitment_soccer.jpg');
  });

  testWidgets('top three trophies appear beside the score, not in rank badges', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: Column(children: [
        for (var rank = 1; rank <= 4; rank++)
          SportRankingRow(
            row: RankedSportEntry(rank, SportRankingEntry(
              id: 'team-$rank', sport: RankingSport.basketball,
              name: 'Team $rank', wins: 10 - rank, losses: rank,
            )),
            mine: false,
          ),
      ]))),
    ));
    expect(find.byIcon(Icons.emoji_events_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.military_tech_rounded), findsNothing);
    expect(find.descendant(of: find.byType(RankBadge), matching: find.byIcon(Icons.emoji_events_rounded)), findsNothing);
    for (var rank = 1; rank <= 3; rank++) {
      final trophy = find.byKey(Key('ranking-trophy-team-$rank'));
      final score = find.text('${(100 - rank * 10).toStringAsFixed(1)}%');
      expect(trophy, findsOneWidget);
      expect(tester.getCenter(trophy).dx, lessThan(tester.getCenter(score).dx));
      expect(tester.widget<Icon>(trophy).color, medalColors(rank)!.$1);
    }
    expect(find.byKey(const Key('ranking-trophy-team-4')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selector uses balls and a vector shoe instead of photos', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
        return SportPhotoStrip(
          sports: const ['농구', '런닝', '축구'],
          selected: selected,
          keyPrefix: 'test-sport',
          compact: true,
          onSelected: (value) => setState(() => selected = value),
        );
      })),
    ));
    expect(find.byIcon(Icons.sports_basketball), findsOneWidget);
    expect(find.byIcon(Icons.sports_soccer), findsOneWidget);
    expect(find.byType(RunningShoeIcon), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    await tester.tap(find.byKey(const Key('test-sport-런닝')));
    await tester.pumpAndSettle();
    expect(selected, '런닝');
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
