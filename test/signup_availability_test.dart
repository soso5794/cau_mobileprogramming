import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'email_verification_test.dart'
    show appFor, response, fillSignup, challenge;
import 'support/member_test_support.dart';

void main() {
  testWidgets(
    'local duplicate email and nickname appear by the field; editing clears the check',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.signUp(
        '기존회원',
        'known@example.test',
        'TestPass123!',
        true,
      );
      await app.members.logout();
      await openApp(tester, app, location: '/signup');
      await tester.enterText(find.byKey(const Key('signup-name')), '새회원');
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        ' KNOWN@example.test ',
      );
      await keyTap(tester, 'signup-check');
      expect(app.members.errorField, 'email');
      expect(find.textContaining('이미 가입된 이메일'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'new@example.test',
      );
      expect(app.members.error, isNull);
      await tester.enterText(find.byKey(const Key('signup-name')), '기존회원');
      await keyTap(tester, 'signup-check');
      expect(app.members.errorField, 'nickname');
      expect(find.text('이미 사용 중인 닉네임입니다.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('signup-name')), '새회원');
      await keyTap(tester, 'signup-check');
      expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsOneWidget);
      expect(app.members.profile, isNull);
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'changed@example.test',
      );
      await tester.pump();
      expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsNothing);
    },
  );

  testWidgets(
    'shared duplicate blocks signup mail and shows field error; next email can be checked',
    (tester) async {
      var requests = 0;
      final app = appFor((request) async {
        requests++;
        final data = jsonDecode(request.body) as Map;
        if (request.url.path.endsWith('email-request')) {
          expect(data['purpose'], 'signup');
          return response({'error': 'ACCOUNT_EXISTS'}, 409);
        }
        expect(request.url.path.endsWith('signup-check'), isTrue);
        return data['nickname'] == '기존회원'
            ? response({'error': 'NICKNAME_TAKEN'}, 409)
            : response({'available': true});
      });
      await openApp(tester, app, location: '/signup');
      await fillSignup(tester);
      await keyTap(tester, 'email-send-code');
      expect(app.members.errorField, 'email');
      expect(find.textContaining('이미 공용 서버에 가입된 이메일'), findsOneWidget);
      expect(find.byKey(const Key('email-verification-code')), findsNothing);
      expect(requests, 1);
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'new@example.test',
      );
      await tester.enterText(find.byKey(const Key('signup-name')), '기존회원');
      await keyTap(tester, 'signup-check');
      expect(app.members.errorField, 'nickname');
      await tester.enterText(find.byKey(const Key('signup-name')), '새회원');
      await keyTap(tester, 'signup-check');
      expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsOneWidget);
      expect(app.members.profile, isNull);
    },
  );

  testWidgets('late duplicate response for edited input is discarded', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final app = appFor((_) => pending.future);
    await openApp(tester, app, location: '/signup');
    await fillSignup(tester);
    await keyTap(tester, 'signup-check');
    await tester.enterText(
      find.byKey(const Key('signup-email')),
      'changed@example.test',
    );
    pending.complete(response({'error': 'ACCOUNT_EXISTS'}, 409));
    await tester.pumpAndSettle();
    expect(app.members.error, isNull);
    expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsNothing);
  });

  testWidgets(
    'signup rechecks after availability succeeds; network failure never says available',
    (tester) async {
      var offline = false;
      final app = appFor((request) async {
        if (offline) throw http.ClientException('offline');
        if (request.url.path.endsWith('signup-check')) {
          return response({'available': true});
        }
        if (request.url.path.endsWith('email-request')) {
          return response(challenge);
        }
        return response({'error': 'ACCOUNT_EXISTS'}, 409);
      });
      await openApp(tester, app, location: '/signup');
      await fillSignup(tester);
      await keyTap(tester, 'signup-check');
      await keyTap(tester, 'email-send-code');
      await tester.enterText(
        find.byKey(const Key('email-verification-code')),
        '123456',
      );
      await keyTap(tester, 'signup-submit');
      expect(app.members.errorField, 'email');
      expect(app.members.profile, isNull);
      expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsNothing);
      offline = true;
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'new@example.test',
      );
      await keyTap(tester, 'signup-check');
      expect(find.textContaining('공용 서버에 연결하지 못했어요'), findsOneWidget);
      expect(find.text('현재 사용 가능한 이메일과 닉네임입니다.'), findsNothing);
    },
  );

  testWidgets(
    'late duplicate email-send response does not label a newly edited email',
    (tester) async {
      final pending = Completer<http.Response>();
      final app = appFor((_) => pending.future);
      await openApp(tester, app, location: '/signup');
      await fillSignup(tester);
      await keyTap(tester, 'email-send-code');
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'changed@example.test',
      );
      pending.complete(response({'error': 'ACCOUNT_EXISTS'}, 409));
      await tester.pumpAndSettle();
      expect(app.members.error, isNull);
      expect(find.byKey(const Key('email-verification-code')), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('email-send-code')))
            .onPressed,
        isNotNull,
      );
    },
  );
}
