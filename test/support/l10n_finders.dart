import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The [Text] built for [key]. Works whether the key sits on a plain [Text]
/// or on an `AppText`, which builds its translated [Text] underneath.
Finder keyText(Key key) => find.descendant(
  of: find.byKey(key),
  matching: find.byType(Text),
  matchRoot: true,
);

/// Taps the app bar back button. `tester.pageBack()` only looks for the
/// English "Back" tooltip, but the app now uses Korean Material
/// localizations in tests ("뒤로").
Future<void> tapBack(WidgetTester tester) async {
  var back = find.byType(BackButton);
  if (back.evaluate().isEmpty) back = find.byTooltip('뒤로');
  if (back.evaluate().isEmpty) back = find.byTooltip('Back');
  if (back.evaluate().isEmpty) {
    back = find.widgetWithIcon(IconButton, Icons.arrow_back);
  }
  expect(back, findsOneWidget, reason: 'One back button expected on screen');
  await tester.tap(back);
}
