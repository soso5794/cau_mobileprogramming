import 'package:exercise_assist/community/community_navigation.dart';
import 'package:exercise_assist/design/tab_scroll_to_top.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder get pages => find.byKey(const Key('first-pages'));
Finder get indicator => find.byKey(const Key('first-indicator'));

double page(WidgetTester tester) =>
    tester.widget<PageView>(pages).controller!.page!;

Future<void> swipe(WidgetTester tester, {bool next = true}) async {
  await tester.drag(pages, Offset(next ? -500 : 500, 0));
  await tester.pumpAndSettle();
}

Widget harness({
  bool reducedMotion = false,
  bool active = true,
  List<int> requests = const [0, 0, 0, 0, 0],
  ValueChanged<bool>? onChanged,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reducedMotion),
    child: TabScrollRequest(
      counts: requests,
      child: Scaffold(
        body: CommunitySubtabPager(
          labels: const ['첫 번째', '두 번째'],
          keys: const ['first', 'second'],
          active: active,
          onChanged: onChanged,
          children: [
            for (final name in ['first', 'second'])
              ListView(
                key: PageStorageKey('$name-list'),
                primary: true,
                children: [
                  TextButton(onPressed: () {}, child: Text('$name action')),
                  for (var i = 0; i < 40; i++)
                    SizedBox(height: 65, child: Text('$name row $i')),
                ],
              ),
          ],
        ),
      ),
    ),
  ),
);

ScrollableState vertical(WidgetTester tester, String name) =>
    tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(PageStorageKey('$name-list'), skipOffstage: false),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          skipOffstage: false,
        ),
        skipOffstage: false,
      ),
    );

void main() {
  testWidgets('swipes both ways, stops at ends and follows cancelled drags', (
    tester,
  ) async {
    final changes = <bool>[];
    await tester.pumpWidget(harness(onChanged: changes.add));
    final left = tester.getTopLeft(indicator).dx;
    final right = tester.getTopLeft(find.byKey(const Key('second'))).dx;
    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-150, 0));
    await tester.pump();
    expect(tester.getTopLeft(indicator).dx, greaterThan(left));
    expect(tester.getTopLeft(indicator).dx, lessThan(right));
    await gesture.moveBy(const Offset(170, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(page(tester), 0);
    expect(tester.getTopLeft(indicator).dx, left);
    expect(changes, isEmpty);
    await swipe(tester);
    expect(page(tester), 1);
    expect(tester.getTopLeft(indicator).dx, right);
    await swipe(tester);
    expect(page(tester), 1);
    await swipe(tester, next: false);
    expect(page(tester), 0);
    await swipe(tester, next: false);
    expect(page(tester), 0);
    expect(changes, [true, false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('button jumps content and moves underline over 240ms', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    final left = tester.getTopLeft(indicator).dx;
    final right = tester.getTopLeft(find.byKey(const Key('second'))).dx;
    await tester.tap(find.byKey(const Key('second')));
    await tester.pump();
    expect(page(tester), 1);
    expect(tester.getTopLeft(indicator).dx, left);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getTopLeft(indicator).dx, greaterThan(left));
    expect(tester.getTopLeft(indicator).dx, lessThan(right));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getTopLeft(indicator).dx, right);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rapid retargeting yields to a drag and disposes safely', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    for (final name in ['second', 'first', 'second']) {
      await tester.tap(find.byKey(Key(name)));
      await tester.pump(const Duration(milliseconds: 35));
    }
    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(150, 0));
    await tester.pump();
    final position = page(tester);
    final firstRect = tester.getRect(find.byKey(const Key('first')));
    expect(
      tester.getTopLeft(indicator).dx,
      closeTo(firstRect.left + firstRect.width * position, .01),
    );
    await gesture.moveBy(const Offset(500, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(page(tester), 0);
    await tester.tap(find.byKey(const Key('second')));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'each list keeps its offset and only active page scrolls to top',
    (tester) async {
      await tester.pumpWidget(harness());
      vertical(tester, 'first').position.jumpTo(300);
      await swipe(tester);
      vertical(tester, 'second').position.jumpTo(450);
      await tester.pumpWidget(harness(requests: const [0, 1, 0, 0, 0]));
      await tester.pumpAndSettle();
      expect(vertical(tester, 'first').position.pixels, 300);
      expect(vertical(tester, 'second').position.pixels, 0);
      await swipe(tester, next: false);
      expect(vertical(tester, 'first').position.pixels, 300);
      await tester.pumpWidget(
        harness(active: false, requests: const [0, 2, 0, 0, 0]),
      );
      await tester.pumpAndSettle();
      expect(vertical(tester, 'first').position.pixels, 300);
      await tester.pumpWidget(
        harness(active: true, requests: const [0, 2, 0, 0, 0]),
      );
      await tester.pumpAndSettle();
      expect(vertical(tester, 'first').position.pixels, 300);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mouse drag pages and reduced motion selects immediately', (
    tester,
  ) async {
    await tester.pumpWidget(harness(reducedMotion: true));
    await tester.tap(find.byKey(const Key('second')));
    await tester.pump();
    expect(page(tester), 1);
    expect(
      tester.getTopLeft(indicator).dx,
      tester.getTopLeft(find.byKey(const Key('second'))).dx,
    );
    final mouse = await tester.startGesture(
      tester.getCenter(pages),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(20, 0));
    await mouse.moveBy(const Offset(500, 0));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(page(tester), 0);
    expect(
      tester.getTopLeft(indicator).dx,
      tester.getTopLeft(find.byKey(const Key('first'))).dx,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('only visible page participates in semantics and focus', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(harness());
    await swipe(tester);
    await swipe(tester, next: false);
    for (final name in ['first', 'second']) {
      final focus = tester.widget<ExcludeFocus>(
        find
            .ancestor(
              of: find.byKey(PageStorageKey('$name-list'), skipOffstage: false),
              matching: find.byType(ExcludeFocus, skipOffstage: false),
            )
            .first,
      );
      expect(focus.excluding, name == 'second');
    }
    expect(find.bySemanticsLabel('first action'), findsOneWidget);
    expect(find.bySemanticsLabel('second action'), findsNothing);
    expect(
      tester.getSemantics(find.byKey(const Key('first'))),
      matchesSemantics(
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
        label: '첫 번째',
      ),
    );
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });
}
