import 'dart:ui' as ui;

import 'package:exercise_assist/design/photo_cards.dart';
import 'package:exercise_assist/design/app_header.dart';
import 'package:exercise_assist/screens/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart';
import 'support/l10n_finders.dart';

Finder _list(String key) => find.byKey(PageStorageKey(key));

Finder _scroll(String key) => find
    .descendant(
      of: _list(key),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    )
    .first;

Finder _firstChild(WidgetTester tester, String key) {
  final list = tester.widget<ListView>(_list(key));
  final children = list.childrenDelegate as SliverChildListDelegate;
  return find.byWidget(children.children.first);
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('header paints a translucent surface in $brightness', (
      tester,
    ) async {
      final app = makeApp();
      final background = ValueNotifier<Color>(Colors.blue);
      addTearDown(app.dispose);
      addTearDown(background.dispose);
      final scheme =
          ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: brightness,
          ).copyWith(
            surface: brightness == Brightness.light
                ? Colors.white
                : Colors.black,
          );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: MaterialApp(
            theme: ThemeData(colorScheme: scheme),
            home: ValueListenableBuilder<Color>(
              valueListenable: background,
              builder: (context, color, _) => Scaffold(
                extendBodyBehindAppBar: true,
                appBar: const HomeAppBar(index: 2),
                body: ColoredBox(color: color, child: const SizedBox.expand()),
              ),
            ),
          ),
        ),
      );
      Future<List<List<int>>> sample() async {
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        return (await tester.runAsync(() async {
          final picture = await boundary.toImage();
          final bytes = await picture.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          final rgb = [
            for (final y in [
              5,
              tester.getRect(find.byType(AppBar)).bottom.toInt() - 5,
            ])
              [
                for (var channel = 0; channel < 3; channel++)
                  bytes!.getUint8((y * picture.width + 5) * 4 + channel),
              ],
          ];
          picture.dispose();
          return rgb;
        }))!;
      }

      final blue = await sample();
      background.value = Colors.red;
      final red = await sample();
      final topChange = (blue[0][2] - red[0][2]).abs();
      final bottomChange = (blue[1][2] - red[1][2]).abs();
      expect(topChange, inInclusiveRange(6, 18));
      expect(bottomChange, inInclusiveRange(10, 35));
      expect(
        bottomChange,
        greaterThan(topChange),
        reason: 'the top must hide the backdrop more than the bottom',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final viewport in [
    (size: const Size(390, 844), scale: 1.0),
    (size: const Size(320, 740), scale: 2.0),
    (size: const Size(844, 390), scale: 1.0),
  ]) {
    testWidgets('main headers keep controls clear at $viewport', (
      tester,
    ) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      tester.view.padding = const FakeViewPadding(top: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await openApp(
        tester,
        app,
        location: '/sports',
        size: viewport.size,
        scale: viewport.scale,
      );

      for (final destination in ['홈', '커뮤니티', '지도', '랭킹·팀', '내정보']) {
        await tester.tap(
          find.widgetWithText(NavigationDestination, destination),
        );
        await tester.pumpAndSettle();
        final header = tester.getRect(find.byType(AppBar));
        expect(header.top, 0);
        expect(header.width, viewport.size.width);
        expect(find.byType(HomeAppBar), findsOneWidget);

        final control = switch (destination) {
          '홈' => find.byType(PhotoHeroBanner).first,
          '커뮤니티' => find.byKey(const Key('community-category-groups')),
          '지도' => find.byKey(const Key('map-search-field')),
          '랭킹·팀' => find.byKey(const Key('ranking-section-ranking')),
          _ => _firstChild(tester, 'profile-info-scroll'),
        };
        expect(
          tester.getTopLeft(control).dy,
          greaterThanOrEqualTo(header.bottom),
          reason: '$destination controls must stay below the header',
        );
        if (destination == '커뮤니티' || destination == '랭킹·팀') {
          final fixedSurface = tester.getRect(find.byType(AppHeaderSurface));
          final lastControl = destination == '커뮤니티'
              ? find.byKey(const Key('match-find-posts'))
              : find.byKey(const Key('ranking-header-viewport'));
          expect(fixedSurface.top, 0);
          expect(
            fixedSurface.bottom,
            greaterThanOrEqualTo(tester.getRect(lastControl).bottom),
          );
          final key = destination == '커뮤니티'
              ? 'find-groups-list'
              : 'sport-rankings-basketball';
          final first = _firstChild(tester, key);
          expect(
            tester.getTopLeft(first).dy,
            greaterThanOrEqualTo(fixedSurface.bottom),
          );
          final bottom = tester.getRect(find.byType(NavigationBar)).top;
          await tester.dragFrom(
            Offset(viewport.size.width / 2, (fixedSurface.bottom + bottom) / 2),
            const Offset(0, -80),
          );
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byType(AppHeaderSurface)), fixedSurface);
          expect(
            tester.getRect(first).overlaps(fixedSurface),
            isTrue,
            reason: 'lists must scroll behind the entire fixed header',
          );
          await tester.tap(
            find.widgetWithText(NavigationDestination, destination),
          );
          await tester.pumpAndSettle();
          if (destination == '커뮤니티') {
            await tester.tap(find.byKey(const Key('community-category-mates')));
            await tester.pumpAndSettle();
            final mateSurface = tester.getRect(find.byType(AppHeaderSurface));
            expect(
              mateSurface.bottom,
              greaterThanOrEqualTo(
                tester.getRect(find.byKey(const Key('mate-history'))).bottom,
              ),
            );
            expect(
              tester
                  .getTopLeft(_firstChild(tester, 'mate-recommendations-list'))
                  .dy,
              greaterThanOrEqualTo(mateSurface.bottom),
            );
          } else {
            await tester.tap(find.byKey(const Key('ranking-sport-running')));
            await tester.pumpAndSettle();
            final runningSurface = tester.getRect(
              find.byType(AppHeaderSurface),
            );
            expect(
              runningSurface.bottom,
              greaterThanOrEqualTo(
                tester
                    .getRect(find.byKey(const Key('ranking-header-viewport')))
                    .bottom,
              ),
            );
            expect(
              tester
                  .getTopLeft(_firstChild(tester, 'sport-rankings-runningFive'))
                  .dy,
              greaterThanOrEqualTo(runningSurface.bottom),
            );
          }
        }
        if (destination == '지도') {
          expect(
            tester.getTopLeft(find.byType(FlutterMap)).dy,
            0,
            reason: 'map tiles must continue behind the translucent header',
          );
          await tester.tap(control);
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(control).focusNode?.hasFocus ??
                FocusManager.instance.primaryFocus?.hasFocus,
            isTrue,
          );
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const Key('profile-tab-calendar')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(_firstChild(tester, 'profile-calendar-scroll')).dy,
        greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'scrolling passes behind the header and its actions stay usable',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(tester, app, location: '/sports');
      final header = tester.getRect(find.byType(AppBar));
      final hero = find.byType(PhotoHeroBanner).first;
      await tester.drag(_scroll('home-dashboard'), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getRect(hero).overlaps(header), isTrue);
      expect(tester.getTopLeft(_list('home-dashboard')).dy, 0);
      await tester.tap(find.byKey(const Key('home-qr-attendance')));
      await tester.pumpAndSettle();
      expect(find.byType(HomeAppBar), findsNothing);
      await tapBack(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(NavigationDestination, '내정보'));
      await tester.pumpAndSettle();
      await tester.drag(_scroll('profile-info-scroll'), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_list('profile-info-scroll')).dy, 0);
      expect(
        tester
            .getRect(_firstChild(tester, 'profile-info-scroll'))
            .overlaps(tester.getRect(find.byType(AppBar))),
        isTrue,
      );
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeAppBar), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'profile rotation updates header clearance without resetting scroll',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(
        tester,
        app,
        location: '/me',
        size: const Size(320, 740),
        scale: 2,
      );
      final scroll = tester.state<ScrollableState>(
        _scroll('profile-info-scroll'),
      );
      await tester.drag(_scroll('profile-info-scroll'), const Offset(0, -150));
      await tester.pumpAndSettle();
      final offset = scroll.position.pixels;
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, offset);
      await tester.tap(find.widgetWithText(NavigationDestination, '내정보'));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, 0);
      expect(
        tester.getTopLeft(_firstChild(tester, 'profile-info-scroll')).dy,
        greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
