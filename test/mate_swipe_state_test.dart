import 'dart:async';

import 'package:exercise_assist/ai/ai_gateway.dart';
import 'package:exercise_assist/ai/ai_settings.dart';
import 'package:exercise_assist/features/mate_matching_screen.dart';
import 'package:exercise_assist/members/member_controller.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart' show TestHasher;

class PendingMateAi implements AiGateway {
  final pending = <Completer<String>>[];
  @override
  Future<String> answer(
    List<AiTurn> history, {
    AiRequestPurpose purpose = AiRequestPurpose.general,
    AiReplyLanguage? replyLanguage,
  }) {
    expect(purpose, AiRequestPurpose.mateMatch);
    final reply = Completer<String>();
    pending.add(reply);
    return reply.future;
  }

  @override
  void close() {}
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'mate AI request/error/retry survives paging in ${dark ? 'dark' : 'light'} theme',
      (tester) async {
        final ai = PendingMateAi();
        final app = AppState(
          aiGateway: ai,
          members: MemberController(
            MemberRepository(store: MemoryMemberStore(), hasher: TestHasher()),
          ),
        );
        await app.members.initialize();
        await app.members.useDemo('demo-basketball');
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          app.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: app,
            child: MaterialApp(
              theme: dark
                  ? ThemeData.dark(useMaterial3: true)
                  : AppTheme.light(),
              home: const MateMatchingScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final button = find.byKey(const Key('ai-mate-match-analyze'));
        final pager = find.byKey(const Key('mate-recommendations-pages'));
        Future<void> changePage(bool next, {bool settle = true}) async {
          final area = tester.getRect(pager);
          await tester.dragFrom(
            Offset(area.center.dx, area.bottom - 60),
            Offset((next ? -1 : 1) * area.width * .85, 0),
          );
          if (settle) {
            await tester.pumpAndSettle();
          } else {
            await tester.pump(const Duration(milliseconds: 600));
          }
        }

        await tester.scrollUntilVisible(
          button,
          240,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .hitTestable()
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump();
        expect(ai.pending, hasLength(1));
        await changePage(true);
        expect(find.text('함께 인증한 메이트가 아직 없어요.'), findsOneWidget);
        // Completing while history is visible must preserve the failure on return.
        ai.pending.single.completeError(
          const AiFailure('연결이 끊겼어요. 다시 시도해주세요.'),
        );
        await tester.pumpAndSettle();
        await changePage(false);
        expect(find.textContaining('연결이 끊겼어요. 다시 시도해주세요.'), findsOneWidget);
        expect(ai.pending, hasLength(1));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump();
        await changePage(true);
        expect(ai.pending, hasLength(2));
        ai.pending.last.complete(
          List.filled(30, '함께 운동하기 좋은 메이트예요.').join(' '),
        );
        await tester.pumpAndSettle();
        await changePage(false);
        final summary = find.textContaining('함께 운동하기 좋은 메이트예요.');
        await tester.ensureVisible(summary);
        await tester.pumpAndSettle();
        expect(summary, findsOneWidget);
        expect(ai.pending, hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
