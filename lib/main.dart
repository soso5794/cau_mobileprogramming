import 'league/local_league.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'design/offline_banner.dart';
import 'shared/network_status.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_language.dart';
import 'l10n/app_localizations.dart';

import 'models/app_state.dart';
import 'members/member_controller.dart';
import 'members/member_repository.dart';
import 'members/member_store.dart';
import 'shared/app_mode.dart';
import 'shared/local_services.dart';
import 'shared/shared_member_repository.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';
import 'notifications/notification_center.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = AppLanguageController();
  await language.load();
  // 기본은 로컬 모드: 내정보는 이 기기에 저장하고, 다른 회원·모집글·랭킹은 앱 속 더미 데이터와 연결한다.
  // 공용 서버를 쓰려면 --dart-define=USE_SERVER=true (lib/shared/app_mode.dart 참고)
  final MemberRepository repository = useServer
      ? SharedMemberRepository(
          store: PreferencesMemberStore(),
          sessionStore: PreferencesMemberStore(
            storageKey: 'exercise_assist_shared_session_v1',
          ),
        )
      : MemberRepository(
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
  if (!useServer) {
    // 로컬 모드: 참가·병합·지도 핀을 시연할 수 있게 "예시 회원" 모집글을 준비한다.
    try {
      await repository.ensureLocalSamplePosts(DateTime.now());
    } catch (_) {} // 예시 데이터 준비 실패는 앱 사용을 막지 않는다
  }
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
  late final AppState _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    _language = widget.language ?? AppLanguageController();
    _syncLanguage();
    _language.addListener(_syncLanguage);
    _language.load();
  }

  void _syncLanguage() => _app.appLanguageCode = _language.locale.languageCode;

  @override
  void dispose() {
    _router?.dispose();
    _language.removeListener(_syncLanguage);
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
    // 시스템 설정과 관계없이 라이트 테마를 사용한다.
    final app = context.watch<AppState>();
    if (!app.members.ready) {
      return MaterialApp(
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
                    app.members.error ?? '공용 서버에 연결하지 못했어요. 기존 데이터는 보존되어 있어요.',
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
      title: '운동 Assist',
      onGenerateTitle: (context) => context.tr('운동 Assist'),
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
      // Offline / back-online banner above every screen.
      builder: (context, child) =>
          OfflineBanner(status: app.network, child: child ?? const SizedBox()),
    );
  }
}
