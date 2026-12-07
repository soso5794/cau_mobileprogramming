import 'dart:async';

import 'package:exercise_assist/design/offline_banner.dart';
import 'package:exercise_assist/shared/network_status.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeProbe implements NetworkProbe {
  bool value = true;
  int checks = 0;
  final controller = StreamController<void>.broadcast();
  @override
  Future<bool> isOnline() async {
    checks++;
    return value;
  }

  @override
  Stream<void> get changes => controller.stream;
}

void main() {
  Future<(FakeProbe, NetworkStatus)> pumpBanner(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final probe = FakeProbe();
    final status = NetworkStatus(probe: probe);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate],
          builder: (context, child) =>
              OfflineBanner(status: status, child: child!),
          home: const Scaffold(body: Center(child: Text('home'))),
        ),
      ),
    );
    await tester.pump();
    return (probe, status);
  }

  testWidgets('offline banner appears, retries and says back online', (
    tester,
  ) async {
    final (probe, status) = await pumpBanner(tester);
    expect(find.byKey(const Key('offline-banner')), findsNothing);

    probe.value = false;
    probe.controller.add(null);
    await tester.pumpAndSettle();
    expect(status.online, isFalse);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('home'), findsOneWidget, reason: 'the app stays usable');

    final before = probe.checks;
    await tester.tap(find.byKey(const Key('offline-banner-retry')));
    await tester.pumpAndSettle();
    expect(probe.checks, greaterThan(before));
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);

    probe.value = true;
    probe.controller.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Back online.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('online-banner')), findsNothing);
    expect(find.byKey(const Key('offline-banner')), findsNothing);

    status.dispose();
  });

  testWidgets('a timer notices a lost connection without platform events', (
    tester,
  ) async {
    final (probe, status) = await pumpBanner(tester);
    probe.value = false;
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    status.dispose();
  });

  testWidgets('banner fits a narrow screen with 200% text', (tester) async {
    final (probe, status) = await pumpBanner(
      tester,
      size: const Size(320, 640),
      scale: 2,
    );
    probe.value = false;
    probe.controller.add(null);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The banner stays small so the screen below is still usable.
    expect(
      tester.getSize(find.byKey(const Key('offline-banner'))).height,
      lessThan(640 / 3),
    );
    status.dispose();
  });

  test('without a probe the app is always online', () {
    final status = NetworkStatus();
    expect(status.online, isTrue);
    status.dispose();
  });
}
