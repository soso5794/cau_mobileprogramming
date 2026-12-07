import 'package:exercise_assist/design/tab_scroll_to_top.dart';
import 'package:exercise_assist/community/sport_photo_strip.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

Finder listScroll(String key) => find
    .descendant(
      of: find.byKey(PageStorageKey(key), skipOffstage: false),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
        skipOffstage: false,
      ),
      skipOffstage: false,
    )
    .first;

double offset(WidgetTester tester, String key) =>
    tester.state<ScrollableState>(listScroll(key)).position.pixels;

Future<void> expectAnimatedReturn(
  WidgetTester tester,
  String key,
  String destination,
) async {
  await tester.drag(listScroll(key), const Offset(0, -280));
  await tester.pumpAndSettle();
  final start = offset(tester, key);
  expect(start, greaterThan(0));
  await tester.tap(find.widgetWithText(NavigationDestination, destination));
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  expect(offset(tester, key), greaterThan(0));
  expect(offset(tester, key), lessThan(start));
  await tester.pumpAndSettle();
  expect(offset(tester, key), 0);
}

void main() {
  for (final page in [
    ('/sports', '홈', 'home-dashboard', null),
    ('/community', '커뮤니티', 'find-groups-list', null),
    (
      '/community',
      '커뮤니티',
      'mate-recommendations-list',
      'community-category-mates',
    ),
    ('/ranking', '랭킹·팀', 'sport-rankings-basketball', null),
    ('/ranking', '랭킹·팀', 'ranking-team-panel', 'ranking-section-team'),
    (
      '/ranking',
      '랭킹·팀',
      'ranking-tournament-panel',
      'ranking-section-tournament',
    ),
  ]) {
    testWidgets(
      '${page.$3} preserves its offset on return and scrolls on reselect',
      (tester) async {
        final app = makeApp();
        await app.members.initialize();
        await app.members.useDemo('demo-basketball');
        await openApp(
          tester,
          app,
          location: page.$1,
          size: const Size(390, 620),
        );
        if (page.$4 != null) await keyTap(tester, page.$4!);
        await expectAnimatedReturn(tester, page.$3, page.$2);

        await tester.drag(listScroll(page.$3), const Offset(0, -280));
        await tester.pumpAndSettle();
        final saved = offset(tester, page.$3);
        expect(saved, greaterThan(0));
        final other = page.$2 == '홈' ? '내정보' : '홈';
        await tap(tester, find.widgetWithText(NavigationDestination, other));
        // Selecting another tab must leave this tab's stored position alone.
        expect(offset(tester, page.$3), saved);
        await tap(tester, find.widgetWithText(NavigationDestination, page.$2));
        expect(offset(tester, page.$3), saved);
        await tap(tester, find.widgetWithText(NavigationDestination, page.$2));
        expect(offset(tester, page.$3), 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('community scrolls only the visible category and keeps filters', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(
      tester,
      app,
      location: '/community',
      size: const Size(390, 620),
    );
    await keyTap(tester, 'community-sport-농구');
    await tester.drag(listScroll('find-groups-list'), const Offset(0, -280));
    await tester.pumpAndSettle();
    final saved = offset(tester, 'find-groups-list');
    await keyTap(tester, 'community-category-mates');
    await expectAnimatedReturn(tester, 'mate-recommendations-list', '커뮤니티');
    await keyTap(tester, 'community-category-groups');
    expect(offset(tester, 'find-groups-list'), saved);
    await tap(tester, find.widgetWithText(NavigationDestination, '커뮤니티'));
    expect(offset(tester, 'find-groups-list'), 0);
    final sports = tester.widget<SportPhotoStrip>(
      find.byWidgetPredicate(
        (widget) =>
            widget is SportPhotoStrip && widget.keyPrefix == 'community-sport',
      ),
    );
    expect(sports.selected, '농구');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desktop and reduced motion return vertically without moving horizontal lists',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var counts = List.filled(5, 0);
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: TabScrollRequest(
                  counts: counts,
                  child: TabScrollToTop(
                    tabIndex: 0,
                    child: Scaffold(
                      body: Column(
                        children: [
                          SizedBox(
                            height: 60,
                            child: ListView(
                              key: const PageStorageKey('horizontal'),
                              scrollDirection: Axis.horizontal,
                              children: List.generate(
                                20,
                                (i) => SizedBox(width: 100, child: Text('$i')),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              key: const PageStorageKey('vertical'),
                              children: List.generate(
                                30,
                                (i) => SizedBox(height: 60, child: Text('$i')),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.drag(listScroll('vertical'), const Offset(0, -300));
      await tester.pumpAndSettle();
      final horizontal = find.descendant(
        of: find.byKey(const PageStorageKey('horizontal')),
        matching: find.byType(Scrollable),
      );
      await tester.drag(horizontal, const Offset(-250, 0));
      await tester.pumpAndSettle();
      final horizontalState = tester.state<ScrollableState>(horizontal);
      final saved = horizontalState.position.pixels;
      expect(saved, greaterThan(0));
      expect(offset(tester, 'vertical'), greaterThan(0));
      update(() => counts = [1, 0, 0, 0, 0]);
      await tester.pump();
      expect(offset(tester, 'vertical'), 0);
      expect(horizontalState.position.pixels, saved);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('running distance selection survives scrolling to top', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(
      tester,
      app,
      location: '/ranking',
      size: const Size(390, 620),
    );
    await keyTap(tester, 'ranking-sport-running');
    await keyTap(tester, 'ranking-distance-ten');
    await expectAnimatedReturn(tester, 'sport-rankings-runningTen', '랭킹·팀');
    final pages = tester.widget<PageView>(
      find.byKey(const Key('ranking-pages')),
    );
    expect(pages.controller!.page, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map selection scrolls search results and preserves the query', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/map');
    // Local place fixtures provide ten matching results without a server.
    await tester.enterText(
      find.byKey(const ValueKey('map-search-field')),
      '서울',
    );
    await tester.tap(find.byKey(const ValueKey('map-search-button')));
    await tester.pumpAndSettle();
    await expectAnimatedReturn(tester, 'map-search-results', '지도');
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('map-search-field')))
          .controller!
          .text,
      '서울',
    );
    expect(find.byKey(const ValueKey('search-result-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
