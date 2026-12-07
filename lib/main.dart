import 'league/local_league.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'design/offline_banner.dart';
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
      child: const ExerciseAssistApp(),
    ),
  );
}

class ExerciseAssistApp extends StatefulWidget {
  const ExerciseAssistApp({super.key, this.initialLocation});
  final String? initialLocation;

  @override
  State<ExerciseAssistApp> createState() => _ExerciseAssistAppState();
}

class _ExerciseAssistAppState extends State<ExerciseAssistApp> {
  GoRouter? _router;

  @override
  void dispose() {
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 시스템 설정과 관계없이 라이트 테마를 사용한다.
    final app = context.watch<AppState>();
    if (!app.members.ready) {
      return MaterialApp(
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    app.members.error ?? '로컬 데이터를 불러오지 못했어요. 다시 시도해주세요.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: app.members.busy ? null : app.members.initialize,
                    child: const Text('다시 시도'),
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
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: _router,
      // Offline / back-online banner above every screen.
      builder: (context, child) =>
          OfflineBanner(status: app.network, child: child ?? const SizedBox()),
    );
  }
}
