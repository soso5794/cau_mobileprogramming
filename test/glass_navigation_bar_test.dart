import 'dart:ui' show PointerDeviceKind, SemanticsAction, Tristate;

import 'package:exercise_assist/design/tab_scroll_to_top.dart';
import 'package:exercise_assist/screens/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart';

const _paths = ['/sports', '/community', '/map', '/ranking', '/me'];
const _labels = ['홈', '커뮤니티', '지도', '랭킹·팀', '내정보'];
final _indicator = find.byKey(const ValueKey('main-tab-indicator'));

Finder _destination(int index) =>
    find.widgetWithText(NavigationDestination, _labels[index]);

int _selected(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

List<int> _requests(WidgetTester tester) =>
    tester.widget<TabScrollRequest>(find.byType(TabScrollRequest)).counts;

double _cellWidth(WidgetTester tester) =>
    tester.getSize(find.byType(NavigationBar)).width / 5;

Future<GoRouter> _openShell(
  WidgetTester tester, {
  int index = 0,
  Size size = const Size(390, 844),
  double scale = 1,
  Brightness brightness = Brightness.light,
  bool reducedMotion = false,
}) async {
  final app = makeApp();
  await app.members.initialize();
  await app.members.useDemo('demo-basketball');
  final router = GoRouter(
    initialLocation: _paths[index],
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(navigationShell: shell),
        branches: [
          for (var i = 0; i < _paths.length; i++)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: _paths[i],
                  builder: (context, state) => TabScrollToTop(
                    tabIndex: i,
                    child: ListView.builder(
                      key: PageStorageKey('nav-page-$i'),
                      itemCount: 60,
                      itemBuilder: (context, item) =>
                          ListTile(title: Text('${_labels[i]} $item')),
                    ),
                  ),
                  routes: [
                    if (i == 4)
                      GoRoute(
                        path: 'analysis',
                        builder: (context, state) => const Text('분석'),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    app.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp.router(
        routerConfig: router,
        theme: ThemeData(brightness: brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reducedMotion,
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  for (final reducedMotion in [false, true]) {
    testWidgets(
      'dragging between visited tabs preserves offsets (reduced motion: $reducedMotion)',
      (tester) async {
        await _openShell(tester, reducedMotion: reducedMotion);
        Finder scroll(int index) => find.descendant(
          of: find.byKey(PageStorageKey('nav-page-$index')),
          matching: find.byType(Scrollable),
        );
        double offset(int index) =>
            tester.state<ScrollableState>(scroll(index)).position.pixels;
        final saved = <double>[];
        for (var i = 0; i < _paths.length; i++) {
          if (i != 0) {
            await tester.tap(_destination(i));
            await tester.pumpAndSettle();
          }
          await tester.drag(scroll(i), const Offset(0, -350));
          await tester.pumpAndSettle();
          saved.add(offset(i));
          expect(saved[i], greaterThan(0));
        }
        for (final target in [0, 1, 2, 3, 4, 0]) {
          final current = _selected(tester);
          await tester.dragFrom(
            tester.getCenter(_indicator),
            Offset(_cellWidth(tester) * (target - current), 0),
          );
          await tester.pumpAndSettle();
          expect(_selected(tester), target);
          expect(offset(target), saved[target]);
          expect(_requests(tester), [0, 0, 0, 0, 0]);
        }
        await tester.tap(_destination(0));
        await tester.pump();
        await tester.pump();
        if (reducedMotion) expect(offset(0), 0);
        await tester.pumpAndSettle();
        expect(offset(0), 0);
        expect(_requests(tester), [1, 0, 0, 0, 0]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('drag previews continuously and commits only the released tab', (
    tester,
  ) async {
    final router = await _openShell(tester);
    final start = tester.getCenter(_indicator) + const Offset(9, 0);
    final initialLeft = tester.getTopLeft(_indicator).dx;
    final width = _cellWidth(tester);
    final gesture = await tester.startGesture(start);
    for (final position in [0.7, 1.8, 3.6]) {
      await gesture.moveTo(start + Offset(width * position, 0));
      await tester.pump();
      expect(
        tester.getTopLeft(_indicator).dx,
        closeTo(initialLeft + width * position, 0.1),
      );
      expect(_selected(tester), 0);
      expect(router.routeInformationProvider.value.uri.path, '/sports');
      expect(_requests(tester), [0, 0, 0, 0, 0]);
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), 4);
    expect(router.routeInformationProvider.value.uri.path, '/me');
    expect(_requests(tester), [0, 0, 0, 0, 0]);
    expect(
      tester.getCenter(_indicator).dx,
      closeTo(tester.getCenter(_destination(4)).dx, 0.1),
    );
  });

  for (final cancel in [false, true]) {
    testWidgets(
      'return or cancellation preserves the current scroll ($cancel)',
      (tester) async {
        await _openShell(tester);
        final scroll = find.descendant(
          of: find.byKey(const PageStorageKey('nav-page-0')),
          matching: find.byType(Scrollable),
        );
        await tester.drag(scroll, const Offset(0, -350));
        await tester.pumpAndSettle();
        final position = tester.state<ScrollableState>(scroll).position;
        final saved = position.pixels;
        expect(saved, greaterThan(0));
        final start = tester.getCenter(_indicator);
        final gesture = await tester.startGesture(start);
        await gesture.moveTo(start + Offset(_cellWidth(tester) * 3, 0));
        await tester.pump();
        if (cancel) {
          await gesture.cancel();
        } else {
          await gesture.moveTo(start + Offset(_cellWidth(tester) * 0.3, 0));
          await gesture.up();
        }
        await tester.pumpAndSettle();
        expect(_selected(tester), 0);
        expect(_requests(tester), [0, 0, 0, 0, 0]);
        expect(position.pixels, saved);
        expect(
          tester.getCenter(_indicator).dx,
          closeTo(tester.getCenter(_destination(0)).dx, 0.1),
        );
      },
    );
  }

  testWidgets('bounds clamp and consecutive drags work in both directions', (
    tester,
  ) async {
    await _openShell(tester);
    for (final target in [0, 4, 0]) {
      final start = tester.getCenter(_indicator);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(Offset(target == 4 ? 1200 : -1200, 0));
      await tester.pump();
      await tester.pump();
      expect(
        tester.getCenter(_indicator).dx,
        closeTo(tester.getCenter(_destination(target)).dx, 0.1),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_selected(tester), target);
    }
    expect(_requests(tester), [0, 0, 0, 0, 0]);
  });

  testWidgets('a second pointer cancels the drag without selecting a tab', (
    tester,
  ) async {
    await _openShell(tester);
    final gesture = await tester.startGesture(tester.getCenter(_indicator));
    await gesture.moveBy(Offset(_cellWidth(tester) * 3, 0));
    await tester.pump();
    final other = await tester.startGesture(tester.getCenter(_destination(4)));
    await other.moveBy(const Offset(-50, 0));
    await other.cancel();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), 0);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
  });

  testWidgets('drag can interrupt a tap animation at its painted position', (
    tester,
  ) async {
    await _openShell(tester);
    await tester.tap(_destination(4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 55));
    final width = _cellWidth(tester);
    final initialLeft = tester.getTopLeft(_indicator).dx;
    final start = tester.getCenter(_indicator);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(Offset(-width * 0.7, 0));
    await tester.pump();
    expect(
      tester.getTopLeft(_indicator).dx,
      closeTo(initialLeft - width * 0.7, 0.1),
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(_selected(tester), 4);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
  });

  testWidgets('mouse dragging chooses the nearest tab without a fling', (
    tester,
  ) async {
    await _openShell(tester, index: 2);
    final start = tester.getCenter(_indicator);
    final gesture = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(Offset(-_cellWidth(tester) * 0.7, 0));
    await tester.pump();
    expect(_selected(tester), 2);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), 1);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
  });

  testWidgets('unselected tabs and vertical gestures do not drag the pill', (
    tester,
  ) async {
    await _openShell(tester);
    await tester.dragFrom(
      tester.getCenter(_destination(1)),
      const Offset(180, 0),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(tester.getCenter(_indicator), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(_selected(tester), 0);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
    await tester.tap(_destination(1));
    await tester.pumpAndSettle();
    await tester.tap(_destination(1));
    await tester.pumpAndSettle();
    expect(_selected(tester), 1);
    expect(_requests(tester), [0, 1, 0, 0, 0]);
  });

  testWidgets('rotation cancels the old drag and allows a fresh drag', (
    tester,
  ) async {
    await _openShell(tester);
    final gesture = await tester.startGesture(tester.getCenter(_indicator));
    await gesture.moveBy(Offset(_cellWidth(tester) * 3, 0));
    await tester.pump();
    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), 0);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
    await tester.dragFrom(
      tester.getCenter(_indicator),
      Offset(_cellWidth(tester) * 3, 0),
    );
    await tester.pumpAndSettle();
    expect(_selected(tester), 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('external navigation within the same tab cancels the drag', (
    tester,
  ) async {
    final router = await _openShell(tester, index: 4);
    final gesture = await tester.startGesture(tester.getCenter(_indicator));
    await gesture.moveBy(Offset(-_cellWidth(tester) * 3, 0));
    await tester.pump();
    router.go('/me/analysis');
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/me/analysis');
    expect(_selected(tester), 4);
    expect(_requests(tester), [0, 0, 0, 0, 0]);
  });

  testWidgets('reduced motion snaps immediately to the nearest destination', (
    tester,
  ) async {
    await _openShell(tester, reducedMotion: true);
    final gesture = await tester.startGesture(tester.getCenter(_indicator));
    await gesture.moveBy(Offset(_cellWidth(tester) * 1.7, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump();
    expect(_selected(tester), 2);
    expect(
      tester.getCenter(_indicator).dx,
      closeTo(tester.getCenter(_destination(2)).dx, 0.1),
    );
  });

  testWidgets(
    'screen-reader actions and keyboard activation remain available',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _openShell(tester);
      final home = tester.getSemantics(_destination(0));
      expect(home.flagsCollection.isSelected, Tristate.isTrue);
      final community = tester.getSemantics(_destination(1));
      expect(
        community.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      tester
          .renderObject(find.byType(NavigationBar))
          .owner!
          .semanticsOwner!
          .performAction(community.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(_selected(tester), 1);
      final homeFocus = tester.getSemantics(_destination(0));
      expect(
        homeFocus.getSemanticsData().hasAction(SemanticsAction.focus),
        isTrue,
      );
      homeFocus.owner!.performAction(homeFocus.id, SemanticsAction.focus);
      await tester.pump();
      var focused = false;
      for (var i = 0; i < 25 && !focused; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
          element,
        ) {
          final widget = element.widget;
          if (widget is NavigationDestination && widget.label == '내정보') {
            focused = true;
          }
          return !focused;
        });
      }
      expect(focused, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_selected(tester), 4);
      expect(_requests(tester), [0, 0, 0, 0, 0]);
      semantics.dispose();
    },
  );

  for (final brightness in Brightness.values) {
    for (final viewport in [
      (const Size(390, 844), 1.0),
      (const Size(320, 740), 2.0),
      (const Size(844, 390), 1.0),
    ]) {
      testWidgets('drag works at $viewport in $brightness', (tester) async {
        await _openShell(
          tester,
          size: viewport.$1,
          scale: viewport.$2,
          brightness: brightness,
        );
        await tester.dragFrom(
          tester.getCenter(_indicator),
          Offset(_cellWidth(tester), 0),
        );
        await tester.pumpAndSettle();
        expect(_selected(tester), 1);
        expect(_requests(tester), [0, 0, 0, 0, 0]);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
