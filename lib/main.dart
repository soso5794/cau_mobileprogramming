import 'l10n/app_localizations.dart';
import 'l10n/app_language.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'league/local_league.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'design/offline_banner.dart';
import 'design/linkup_brand.dart';
import 'shared/network_status.dart';
import 'package:go_router/go_router.dart';

import 'models/app_state.dart';
import 'members/member_controller.dart';
import 'members/member_repository.dart';
import 'members/member_store.dart';
import 'shared/local_services.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';
import 'notifications/notification_center.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LinkUpStartup());
  // English is the default language until the user switches to Korean.
  final language = AppLanguageController(null, 'en');
  await language.load();
  // 이 배포본은 서버 계정 모드를 사용하지 않습니다.
  // 모든 사용자 데이터는 각 기기에 저장하고, AI 요청만 OpenRouter로 직접 전송합니다.
  final MemberRepository repository = MemberRepository(
    store: PreferencesMemberStore(),
    passwordReset: LocalPasswordResetService(),
    adminGateway: LocalAdminGateway(),
  );
  final app = AppState(
    league: LocalLeague(
      store: PreferencesMemberStore(
        storageKey: 'exercise_assist_device_league_v1',
      ),
      // Example teams and tournaments so reviewers can try every feature.
      seedExamples: true,
    ),
    // Watches the connection for the offline banner.
    network: NetworkStatus.device(),
    members: MemberController(repository),
    notifications: NotificationCenter(
      store: PreferencesMemberStore(storageKey: 'exercise_assist_inbox_v1'),
    ),
  );
  await app.league.restore();
  await app.notifications.restore();
  await app.members.initialize();
  // 참가·병합·지도 핀을 시연할 수 있도록 예시 회원 모집글을 준비합니다.
  try {
    await repository.ensureLocalSamplePosts(DateTime.now());
  } catch (_) {} // 예시 데이터 준비 실패는 앱 사용을 막지 않습니다.
  runApp(
    ChangeNotifierProvider(
      create: (_) => app,
      child: ExerciseAssistApp(language: language),
    ),
  );
}

class ExerciseAssistApp extends StatefulWidget {
  const ExerciseAssistApp({super.key, this.initialLocation, this.language});
  final String? initialLocation;
  final AppLanguageController? language;

  @override
  State<ExerciseAssistApp> createState() => _ExerciseAssistAppState();
}

class _ExerciseAssistAppState extends State<ExerciseAssistApp> {
  GoRouter? _router;
  late final AppLanguageController _language;

  @override
  void initState() {
    super.initState();
    _language = widget.language ?? AppLanguageController();
    _language.load();
  }

  @override
  void dispose() {
    _router?.dispose();
    if (widget.language == null) _language.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppLanguageScope(
    controller: _language,
    child: ListenableBuilder(
      listenable: _language,
      builder: (context, _) => _buildApp(context),
    ),
  );

  Widget _buildApp(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.members.ready) {
      return MaterialApp(
        title: LinkUpBrand.name,
        locale: _language.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    app.members.error ?? '로컬 데이터를 불러오지 못했어요. 다시 시도해주세요.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: app.members.busy ? null : app.members.initialize,
                    child: const AppText('다시 시도'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    _router ??= createAppRouter(app, initialLocation: widget.initialLocation);

    return MaterialApp.router(
      title: LinkUpBrand.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      locale: _language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: _router,
      builder: (context, child) =>
          OfflineBanner(status: app.network, child: child ?? const SizedBox()),
    );
  }
}
