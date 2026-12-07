import 'dart:convert';
import 'dart:typed_data';

import 'package:exercise_assist/ai/ai_gateway.dart';
import 'package:exercise_assist/ai/ai_settings.dart';
import 'package:exercise_assist/ai/ai_settings_screen.dart';
import 'package:exercise_assist/ai/offline_coach.dart';
import 'package:exercise_assist/ai/openrouter_client.dart';
import 'package:exercise_assist/ai/openrouter_gateway.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/recruitment/photo_scan.dart';
import 'package:exercise_assist/recruitment/photo_scan_screen.dart';
import 'package:exercise_assist/screens/ai_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'support/member_test_support.dart';

http.Response _ok(String content, {String model = 'free/model-a'}) =>
    http.Response(
      jsonEncode({
        'model': model,
        'choices': [
          {
            'message': {'content': content},
          },
        ],
      }),
      200,
    );

class _FailingStorage implements AiSettingsStorage {
  @override
  Future<String?> read() async => throw StateError('broken');
  @override
  Future<void> write(String value) async => throw StateError('full');
}

class _EchoAi implements AiGateway {
  @override
  Future<String> answer(
    List<AiTurn> history, {
    AiRequestPurpose purpose = AiRequestPurpose.general,
    AiReplyLanguage? replyLanguage,
  }) async => 'ok';
  @override
  void close() {}
}

// A 1x1 PNG.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  ),
);

void main() {
  group('OpenRouterClient', () {
    test(
      'sends the chosen model and returns the reply and model used',
      () async {
        late Map<String, dynamic> sent;
        final client = OpenRouterClient(
          apiKey: 'test-key',
          client: MockClient((r) async {
            sent = jsonDecode(r.body) as Map<String, dynamic>;
            expect(r.headers['Authorization'], 'Bearer test-key');
            return _ok('Hello');
          }),
        );
        final reply = await client.complete(
          model: 'openrouter/free',
          messages: [
            {'role': 'user', 'content': 'hi'},
          ],
        );
        expect(reply.text, 'Hello');
        expect(reply.model, 'free/model-a');
        expect(sent['model'], 'openrouter/free');
      },
    );

    test(
      'falls back to the configured DeepSeek model when the chosen model is gone',
      () async {
        final models = <String>[];
        final client = OpenRouterClient(
          apiKey: 'k',
          client: MockClient((r) async {
            final model = (jsonDecode(r.body) as Map)['model'] as String;
            models.add(model);
            return model == defaultAiModel
                ? _ok('Fallback answer')
                : http.Response('{"error":{"code":404}}', 404);
          }),
        );
        final reply = await client.complete(
          model: 'inclusionai/ling-3.0-flash-vl:free',
          messages: const [],
        );
        expect(models, [
          'inclusionai/ling-3.0-flash-vl:free',
          defaultAiModel,
        ]);
        expect(reply.text, 'Fallback answer');
      },
    );

    test('retries once when a thinking model returns no text', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = OpenRouterClient(
        apiKey: 'k',
        client: MockClient((r) async {
          bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
          return bodies.length == 1 ? _ok('') : _ok('Second try worked');
        }),
      );
      final reply = await client.complete(
        model: 'inclusionai/ling-3.0-flash-vl:free',
        messages: const [],
        maxTokens: 100,
      );
      expect(reply.text, 'Second try worked');
      expect(bodies.length, 2);
      expect(bodies.last['model'], defaultAiModel);
      expect(bodies.last['max_tokens'], 200);
      expect(bodies.first['reasoning'], {'effort': 'none', 'exclude': true});
    });

    test(
      'maps rate limits, offline errors and a missing key to messages',
      () async {
        Future<String> fail(OpenRouterClient c) async {
          try {
            await c.complete(model: 'openrouter/free', messages: const []);
          } on AiFailure catch (e) {
            return e.message;
          }
          return 'no failure';
        }

        expect(
          await fail(
            OpenRouterClient(
              apiKey: 'k',
              client: MockClient((_) async => http.Response('{}', 429)),
            ),
          ),
          contains('요청 속도'),
        );
        expect(
          await fail(
            OpenRouterClient(
              apiKey: 'k',
              client: MockClient(
                (_) async => throw http.ClientException('off'),
              ),
            ),
          ),
          contains('인터넷에 연결되어 있지 않거나'),
        );
        expect(
          await fail(
            OpenRouterClient(
              apiKey: '',
              client: MockClient((_) async => _ok('x')),
            ),
          ),
          contains('OpenRouter 키가 포함되지'),
        );
        expect(
          await fail(
            OpenRouterClient(
              apiKey: 'k',
              client: MockClient((_) async => _ok('   ')),
            ),
          ),
          contains('AI 응답이 비어'),
        );
      },
    );

    test('extractJsonObject reads fenced JSON and rejects garbage', () {
      expect(extractJsonObject('```json\n{"a": 1}\n```'), {'a': 1});
      expect(extractJsonObject('no json here'), isNull);
      expect(extractJsonObject('{broken'), isNull);
    });
  });

  group('AI settings', () {
    test('round-trips and falls back to defaults on unknown values', () {
      const s = AiSettings(
        model: defaultAiModel,
        tone: AiTone.coach,
        length: AiAnswerLength.detailed,
        language: AiReplyLanguage.korean,
        personalize: false,
      );
      expect(AiSettings.fromJson(s.toJson()), s);
      expect(
        AiSettings.fromJson({
          'model': 'paid/model',
          'tone': 'angry',
          'personalize': 'yes',
        }),
        const AiSettings(),
      );
    });

    test(
      'controller remembers saved settings and survives broken storage',
      () async {
        final storage = MemoryAiSettingsStorage();
        final first = AiSettingsController(storage);
        await first.load();
        expect(first.settings, const AiSettings());
        expect(await first.save(const AiSettings(tone: AiTone.expert)), isTrue);

        final reopened = AiSettingsController(storage);
        await reopened.load();
        expect(reopened.settings.tone, AiTone.expert);

        final broken = AiSettingsController(_FailingStorage());
        await broken.load();
        expect(broken.settings, const AiSettings());
        expect(
          await broken.save(const AiSettings(tone: AiTone.coach)),
          isFalse,
        );
        expect(broken.settings.tone, AiTone.friendly);

        final corrupted = AiSettingsController(
          MemoryAiSettingsStorage('{not json'),
        );
        await corrupted.load();
        expect(corrupted.settings, const AiSettings());
      },
    );

    test('gateway builds its prompt from the saved settings', () async {
      final settings = AiSettingsController(MemoryAiSettingsStorage());
      await settings.save(
        const AiSettings(
          tone: AiTone.coach,
          length: AiAnswerLength.detailed,
          language: AiReplyLanguage.korean,
        ),
      );
      late Map<String, dynamic> sent;
      final gateway = OpenRouterAiGateway(
        settings: settings,
        profileSummary: () => 'favourite sports: basketball',
        client: OpenRouterClient(
          apiKey: 'k',
          client: MockClient((r) async {
            sent = jsonDecode(r.body) as Map<String, dynamic>;
            return _ok('Go!', model: 'free/coach');
          }),
        ),
      );
      final answer = await gateway.answer(const [
        AiTurn('Plan?', fromUser: true),
      ]);
      expect(answer, 'Go!');
      expect(gateway.lastModel, 'free/coach');
      final system = (sent['messages'] as List).first['content'] as String;
      expect(system, contains('Reply in Korean'));
      expect(system, contains('strict coach'));
      expect(system, contains('step-by-step'));
      expect(system, contains('favourite sports: basketball'));
      expect((sent['messages'] as List).last['content'], 'Plan?');

      // A screen-level app-language selection must override the saved AI reply language.
      await gateway.answer(
        const [AiTurn('Weekly plan?', fromUser: true)],
        replyLanguage: AiReplyLanguage.english,
      );
      final overriddenSystem =
          (sent['messages'] as List).first['content'] as String;
      expect(overriddenSystem, contains('Reply in English'));
      expect(settings.settings.language, AiReplyLanguage.korean);

      await settings.save(settings.settings.copyWith(personalize: false));
      await gateway.answer(const [AiTurn('Again', fromUser: true)]);
      expect(
        ((sent['messages'] as List).first['content'] as String),
        isNot(contains('About the user')),
      );
    });
  });

  group('Offline fallback', () {
    test(
      'coach chat answers with an offline tip when the AI is busy',
      () async {
        final gateway = OpenRouterAiGateway(
          settings: AiSettingsController(MemoryAiSettingsStorage()),
          client: OpenRouterClient(
            apiKey: 'k',
            client: MockClient((_) async => http.Response('{}', 429)),
          ),
        );
        final answer = await gateway.answer(const [
          AiTurn('How should I start running?', fromUser: true),
        ]);
        expect(answer, contains('요청 속도'));
        expect(answer, contains('offline tip'));
        expect(answer, contains('pace where you can still talk'));
        expect(gateway.lastModel, 'offline tip');

        await expectLater(
          gateway.answer(const [
            AiTurn('compare', fromUser: true),
          ], purpose: AiRequestPurpose.mateMatch),
          throwsA(isA<AiFailure>()),
        );
      },
    );

    test('offline tips understand English and Korean keywords', () {
      expect(offlineCoachTip('my knee hurts'), contains('see a doctor'));
      expect(offlineCoachTip('농구 드리블'), contains('layups'));
      expect(offlineCoachTip('rainy day workout'), contains('indoors'));
      expect(offlineCoachTip('hello'), contains('balanced week'));
    });
  });

  group('Photo scan', () {
    final today = DateTime(2026, 12, 7);

    test('keeps valid details and drops unsafe ones', () {
      final r = PhotoScanResult.fromJson({
        'sport': 'Basketball',
        'place': '  Hangang Park court  ',
        'date': '2026-12-12',
        'start': '19:00',
        'end': '18:00',
        'minPeople': 8,
        'maxPeople': 4,
        'notes': 'x' * 400,
      }, today);
      expect(r.sport, '농구');
      expect(r.place, 'Hangang Park court');
      expect(r.date, DateTime(2026, 12, 12));
      expect(r.start, const TimeOfDay(hour: 19, minute: 0));
      expect(r.end, isNull, reason: 'end before start is dropped');
      expect((r.minPeople, r.maxPeople), (4, 8));
      expect(r.notes!.length, 300);

      final junk = PhotoScanResult.fromJson({
        'sport': 'chess',
        'place': 'null',
        'date': '2020-01-01',
        'start': '25:00',
        'minPeople': 0,
        'maxPeople': 500,
      }, today);
      expect(junk.isEmpty, isTrue);
    });

    test('sends the photo as an image part and parses the JSON answer', () async {
      late Map<String, dynamic> sent;
      final scanner = PhotoRecruitmentScanner(
        client: OpenRouterClient(
          apiKey: 'k',
          client: MockClient((r) async {
            sent = jsonDecode(r.body) as Map<String, dynamic>;
            return _ok(
              'Sure!\n```json\n{"sport":"soccer","place":"CAU field","date":"2026-12-13","start":"10:00","end":"12:00","minPeople":10,"maxPeople":14,"notes":"Bring shin guards"}\n```',
            );
          }),
        ),
      );
      final r = await scanner.scan(
        _png,
        mimeType: 'image/png',
        settings: const AiSettings(),
        now: today,
      );
      final parts = (sent['messages'] as List).last['content'] as List;
      expect(parts.first['type'], 'text');
      expect(parts.first['text'], contains('Today is 2026-12-07 (Monday)'));
      expect(parts.last['type'], 'image_url');
      expect(
        parts.last['image_url']['url'] as String,
        startsWith('data:image/png;base64,'),
      );
      expect(r.sport, '축구');
      expect(r.fieldCount, 7);

      await expectLater(
        scanner.scan(
          Uint8List(0),
          mimeType: 'image/png',
          settings: const AiSettings(),
        ),
        throwsA(isA<AiFailure>()),
      );
    });
  });

  group('AI screens', () {
    testWidgets('settings screen changes and remembers AI settings', (
      tester,
    ) async {
      // Tall surface so every control of the scrolling screen is built.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = MemoryAiSettingsStorage();
      final app = makeApp(aiSettings: AiSettingsController(storage));
      await app.aiSettings.load();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: const MaterialApp(home: AiSettingsScreen()),
        ),
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('ai-settings-save')))
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.byKey(const Key('ai-tone-expert')));
      await tester.tap(find.byKey(const Key('ai-tone-expert')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('ai-language-korean')));
      await tester.tap(find.byKey(const Key('ai-language-korean')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('ai-settings-save')));
      await tester.tap(find.byKey(const Key('ai-settings-save')));
      await tester.pumpAndSettle();
      expect(app.aiSettings.settings.tone, AiTone.expert);
      expect(app.aiSettings.settings.language, AiReplyLanguage.korean);
      expect(
        find.text('AI settings saved. All AI screens now use them.'),
        findsOneWidget,
      );
      expect(storage.value, contains('expert'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });

    testWidgets(
      'chat screen shows the remembered settings and opens the editor',
      (tester) async {
        final app = makeApp(
          aiSettings: AiSettingsController(
            MemoryAiSettingsStorage(
              jsonEncode(const AiSettings(tone: AiTone.coach).toJson()),
            ),
          ),
        );
        await app.aiSettings.load();
        final g = _EchoAi();
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: app,
            child: MaterialApp(
              home: Scaffold(body: AiChatScreen(gateway: g)),
            ),
          ),
        );
        expect(find.textContaining('Strict coach'), findsOneWidget);
        await tester.tap(find.byKey(const Key('ai-settings-banner')));
        await tester.pumpAndSettle();
        expect(find.byType(AiSettingsScreen), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
    );

    testWidgets('photo scan picks, reads and returns details; errors are shown', (
      tester,
    ) async {
      // Tall surface so every control of the scrolling screen is built.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var fail = true;
      final scanner = PhotoRecruitmentScanner(
        client: OpenRouterClient(
          apiKey: 'k',
          client: MockClient((_) async {
            if (fail) return http.Response('{}', 429);
            return _ok(
              '{"sport":"basketball","place":"CAU gym","start":"19:00","end":"21:00","minPeople":4,"maxPeople":10,"notes":null,"date":null}',
            );
          }),
        ),
      );
      final app = makeApp();
      PhotoScanResult? returned;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async {
                      returned = await Navigator.of(context).push(
                        MaterialPageRoute<PhotoScanResult>(
                          builder: (_) => PhotoScanScreen(
                            formSport: '농구',
                            scanner: scanner,
                            picker: (_) async => _png,
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // The built-in sample poster works without any photos on the device.
      await tester.tap(find.byKey(const Key('photo-scan-sample')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('photo-scan-preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('photo-scan-gallery')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('photo-scan-preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('photo-scan-run')));
      await tester.pumpAndSettle();
      expect(find.textContaining('요청 속도'), findsOneWidget);

      fail = false;
      await tester.ensureVisible(find.byKey(const Key('photo-scan-retry')));
      await tester.tap(find.byKey(const Key('photo-scan-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('photo-scan-result')), findsOneWidget);
      expect(find.text('CAU gym'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('photo-scan-apply')));
      await tester.tap(find.byKey(const Key('photo-scan-apply')));
      await tester.pumpAndSettle();
      expect(returned?.place, 'CAU gym');
      expect(returned?.maxPeople, 10);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });

    test('without a build-time key the app keeps the offline coach', () {
      final app = AppState(
        aiSettings: AiSettingsController(MemoryAiSettingsStorage()),
      );
      expect(OpenRouterClient.isConfigured, isFalse);
      expect(app.usesLocalAi, isTrue);
      expect(app.usesOpenRouter, isFalse);
      app.dispose();
    });
  });
}
