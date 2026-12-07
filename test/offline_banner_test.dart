import 'dart:async';

import 'package:exercise_assist/ai/ai_gateway.dart';
import 'package:exercise_assist/ai/ai_settings.dart';
import 'package:exercise_assist/design/offline_banner.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/screens/ai_chat_screen.dart';
import 'package:exercise_assist/shared/network_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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

class PendingAi implements AiGateway {
  final pending = <Completer<String>>[];
  @override
  Future<String> answer(
    List<AiTurn> history, {
    AiRequestPurpose purpose = AiRequestPurpose.general,
    AiReplyLanguage? replyLanguage,
  }) {
    final c = Completer<String>();
    pending.add(c);
    return c.future;
  }

  @override
  void close() {}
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

  testWidgets('AI chat stops waiting as soon as the connection drops', (
    tester,
  ) async {
    final probe = FakeProbe();
    final gateway = PendingAi();
    final app = AppState(
      aiGateway: gateway,
      network: NetworkStatus(probe: probe),
      aiSettings: AiSettingsController(MemoryAiSettingsStorage()),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          home: Scaffold(body: AiChatScreen(gateway: gateway)),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('ai-input')), 'Plan?');
    await tester.tap(find.byKey(const Key('ai-send')));
    await tester.pump();
    expect(gateway.pending, hasLength(1));

    probe.value = false;
    probe.controller.add(null);
    await tester.pumpAndSettle();
    expect(find.textContaining('인터넷 연결이 끊겼어요'), findsOneWidget);
    expect(find.byKey(const Key('ai-retry')), findsOneWidget);

    // A late answer from the dropped request is ignored.
    gateway.pending.first.complete('late answer');
    await tester.pumpAndSettle();
    expect(find.text('late answer'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}
