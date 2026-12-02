import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:exercise_assist/members/member_controller.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:exercise_assist/members/profile_editor_screen.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/shared/shared_api.dart';
import 'package:exercise_assist/shared/shared_member_repository.dart';
import 'support/member_test_support.dart';

http.Response response(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, Object?> snapshot({
  bool verified = false,
  String onboarding = 'pending',
}) {
  final p = MemberProfile(
    id: 'member@example.test',
    email: 'member@example.test',
    nickname: '인증회원',
    onboarding: onboarding,
  );
  return {
    'token': 'a' * 64,
    'emailVerified': verified,
    'profile': p.toJson(),
    'profiles': [p.toJson()],
    'role': 'member',
    'matchingProfiles': [],
    'versions': {p.id: 1},
    'operations': {
      'rankings': <Object>[],
      'posts': <Object>[],
      'logs': <Object>[],
    },
    'operationsVersion': 1,
  };
}

AppState appFor(Future<http.Response> Function(http.Request) handler) =>
    AppState(
      members: MemberController(
        SharedMemberRepository(
          store: MemoryMemberStore(),
          sessionStore: MemoryMemberStore(),
          api: SharedApi(
            client: MockClient(handler),
            baseUrl: Uri.parse('http://localhost'),
          ),
        ),
      ),
    );
const challenge = {
  'challengeId': 'challenge-id',
  'expiresInSeconds': 600,
  'retryAfterSeconds': 60,
};

Future<void> fillSignup(WidgetTester tester) async {
  for (final entry in {
    'signup-name': '인증회원',
    'signup-email': 'member@example.test',
    'signup-password': 'TestPassword123!',
    'signup-confirm': 'TestPassword123!',
  }.entries) {
    await tester.enterText(find.byKey(Key(entry.key)), entry.value);
  }
  await keyTap(tester, 'signup-agreement');
}

void main() {
  testWidgets(
    'shared signup is gated, wrong code stays on form, correct code enters onboarding',
    (tester) async {
      var signupCalls = 0;
      final app = appFor((request) async {
        final body = jsonDecode(request.body) as Map;
        if (request.url.path.endsWith('email-request')) {
          expect(body, {'email': 'member@example.test', 'purpose': 'signup'});
          return response(challenge);
        }
        if (request.url.path.endsWith('signup')) {
          signupCalls++;
          expect(body['challengeId'], 'challenge-id');
          if (body['code'] != '123456') {
            return response({'error': 'EMAIL_INVALID_OR_EXPIRED'}, 400);
          }
          return response(snapshot(verified: true));
        }
        throw StateError('Unexpected request ${request.url}');
      });
      await openApp(tester, app, location: '/signup');
      await fillSignup(tester);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('signup-submit')))
            .onPressed,
        isNull,
      );
      await keyTap(tester, 'email-send-code');
      expect(find.textContaining('주소로 인증번호를 보냈어요'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('email-send-code')))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('email-verification-code')),
        '000000',
      );
      await keyTap(tester, 'signup-submit');
      expect(app.loginId, isNull);
      expect(find.textContaining('이메일 인증번호가 틀렸거나'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('email-verification-code')),
        '123456',
      );
      await keyTap(tester, 'signup-submit');
      expect(signupCalls, 2);
      expect(app.members.emailVerified, isTrue);
      expect(find.byType(ProfileEditorScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'changing email invalidates code and late send response cannot verify new address',
    (tester) async {
      var count = 0;
      final pending = Completer<http.Response>();
      final app = appFor((request) async {
        count++;
        return count == 1 ? response(challenge) : pending.future;
      });
      await openApp(tester, app, location: '/signup');
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'member@example.test',
      );
      await keyTap(tester, 'email-send-code');
      await tester.enterText(
        find.byKey(const Key('email-verification-code')),
        '123456',
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('signup-submit')))
            .onPressed,
        isNotNull,
      );
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'second@example.test',
      );
      await tester.pump();
      expect(find.byKey(const Key('email-verification-code')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('signup-submit')))
            .onPressed,
        isNull,
      );
      await keyTap(tester, 'email-send-code');
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'third@example.test',
      );
      pending.complete(response(challenge));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('email-verification-code')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('signup-submit')))
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'missing mail configuration shows failure without account creation at narrow width',
    (tester) async {
      final app = appFor(
        (_) async => response({'error': 'MAIL_NOT_CONFIGURED'}, 503),
      );
      await openApp(
        tester,
        app,
        location: '/signup',
        size: const Size(320, 800),
        scale: 1.5,
      );
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'member@example.test',
      );
      await keyTap(tester, 'email-send-code');
      await tester.ensureVisible(find.text('서버의 인증메일 발송 설정이 필요해요.'));
      expect(find.text('서버의 인증메일 발송 설정이 필요해요.'), findsOneWidget);
      expect(find.byKey(const Key('email-verification-code')), findsNothing);
      expect(app.loginId, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('existing member verifies in my page without replacing profile', (
    tester,
  ) async {
    final app = appFor((request) async {
      if (request.url.path.endsWith('email-request')) {
        return response(challenge);
      }
      if (request.url.path.endsWith('email-confirm')) {
        expect(jsonDecode(request.body), {
          'challengeId': 'challenge-id',
          'code': '123456',
        });
        return response(snapshot(verified: true, onboarding: 'deferred'));
      }
      return response(snapshot(onboarding: 'deferred'));
    });
    await app.members.login('member@example.test', 'TestPassword123!', true);
    await openApp(tester, app, location: '/me');
    await tap(tester, find.text('내 이메일 인증하기'));
    await keyTap(tester, 'email-send-code');
    await tester.enterText(
      find.byKey(const Key('email-verification-code')),
      '123456',
    );
    await tap(tester, find.text('인증하고 계속'));
    expect(app.members.error, isNull);
    expect(app.members.emailVerified, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('email-verification-status')),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('이메일 인증 완료'), findsOneWidget);
    expect(app.members.profile!.nickname, '인증회원');
    expect(tester.takeException(), isNull);
  });
}
