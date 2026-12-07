import 'package:exercise_assist/ai/ai_settings.dart';
import 'package:exercise_assist/main.dart';
import 'package:exercise_assist/l10n/app_language.dart';
import 'package:exercise_assist/map/location_service.dart';
import 'package:exercise_assist/map/sport_place.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/screens/map_screen.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:exercise_assist/members/member_controller.dart';
import 'package:exercise_assist/members/member_repository.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:exercise_assist/running/running_record_controller.dart';
import 'package:exercise_assist/running/run_location_source.dart';
import 'package:exercise_assist/running/running_session_controller.dart';

// UI tests replace only expensive cryptography, never production wiring.
class TestHasher extends PasswordHasher {
  @override
  Future<Map<String, Object>> hash(String password) async => {'test': password};
  @override
  Future<bool> verify(String password, Map<String, dynamic> stored) async =>
      stored['test'] == password;
}

// Widget tests use a deterministic position instead of native GPS/permissions.
class TestLocationService implements LocationService {
  const TestLocationService();

  @override
  Future<GeoPoint> current() async => SportPlaces.defaultCenter;
}

AppState makeApp({
  MemberStore? store,
  WeatherService? weatherService,
  WeatherService? calendarWeatherService,
  LocationService? locationService,
  RunningRecordController? runningRecords,
  RunLocationSource? runningLocationSource,
  RunningSessionController? runningSession,
  AiSettingsController? aiSettings,
}) => AppState(
  members: MemberController(
    MemberRepository(store: store ?? MemoryMemberStore(), hasher: TestHasher()),
  ),
  weatherService: weatherService,
  calendarWeatherService: calendarWeatherService ?? weatherService,
  locationService: locationService ?? const TestLocationService(),
  runningRecords: runningRecords,
  runningLocationSource: runningLocationSource,
  runningSession: runningSession,
  // AI settings live in memory so tests never touch device storage.
  aiSettings: aiSettings ?? AiSettingsController(MemoryAiSettingsStorage()),
);
Future<GoRouter> openApp(
  WidgetTester tester,
  AppState app, {
  String location = '/',
  Size size = const Size(390, 844),
  double scale = 1,
  AppLanguageController? language,
}) async {
  if (!app.members.ready) await app.members.initialize();
  MapScreen.showTiles = false; // 지도 타일은 네트워크라 UI 테스트에서 끈다.
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: app,
      child: ExerciseAssistApp(initialLocation: location, language: language),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  return tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
      as GoRouter;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> keyTap(WidgetTester tester, String key) =>
    tap(tester, find.byKey(Key(key)));

/// Uses the control itself; its tooltip follows the selected app language.
Future<void> pageBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton).last);
  await tester.pumpAndSettle();
}

Future<void> demoLogin(WidgetTester tester) async {
  await tap(tester, find.text('DEMO 계정으로 둘러보기'));
  await keyTap(tester, 'demo-basketball');
}

Future<void> signup(WidgetTester tester) async {
  for (final entry in {
    'signup-name': '새회원',
    'signup-email': 'new@example.com',
    'signup-password': 'test1234',
    'signup-confirm': 'test1234',
  }.entries) {
    await tester.enterText(find.byKey(Key(entry.key)), entry.value);
  }
  await keyTap(tester, 'signup-agreement');
  await keyTap(tester, 'signup-submit');
}
