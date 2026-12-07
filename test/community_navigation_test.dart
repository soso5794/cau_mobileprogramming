import 'package:exercise_assist/community/sport_photo_strip.dart';
import 'package:exercise_assist/routing/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

void expectCommunityTabs(WidgetTester tester, String sport) {
  expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
  expect(find.byType(NavigationDestination).hitTestable(), findsNWidgets(5));
  expect(
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
    1,
  );
  expect(
    tester.widget<SportPhotoStrip>(find.byType(SportPhotoStrip)).selected,
    sport,
  );
}

void main() {
  for (final sport in ['농구', '축구', '런닝']) {
    final path = '/community/${AppRoutes.sportId(sport)}';

    testWidgets('home $sport tile keeps all tabs and selected sport', (
      tester,
    ) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final router = await openApp(tester, app);

      await keyTap(tester, 'home-sport-$sport');
      expect(router.routeInformationProvider.value.uri.path, path);
      expectCommunityTabs(tester, sport);

      // Leaving and returning to the community tab preserves the sport filter.
      await tap(tester, find.widgetWithText(NavigationDestination, '홈'));
      expect(router.routeInformationProvider.value.uri.path, '/sports');
      await tap(tester, find.widgetWithText(NavigationDestination, '커뮤니티'));
      expectCommunityTabs(tester, sport);

      // Reselecting the active tab returns to the unfiltered community root.
      await tap(tester, find.widgetWithText(NavigationDestination, '커뮤니티'));
      expect(router.routeInformationProvider.value.uri.path, '/community');
      expect(
        tester.widget<SportPhotoStrip>(find.byType(SportPhotoStrip)).selected,
        isNull,
      );
      await keyTap(tester, 'community-sport-$sport');
      expectCommunityTabs(tester, sport);
      expect(tester.takeException(), isNull);
    });

    testWidgets('direct $sport community link keeps all tabs', (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(tester, app, location: path);
      expectCommunityTabs(tester, sport);
      expect(tester.takeException(), isNull);
    });
  }
}
