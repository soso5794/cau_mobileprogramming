import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../routing/app_routes.dart';
import '../notifications/notification_screen.dart';

/// 앱 전체에서 유지되는 5개 기본 탭: 홈·커뮤니티·지도·랭킹·팀·내정보.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _profileScrollRequest = 0;

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  static const _titles = ['운동 Assist', '커뮤니티', '지도', '랭킹·팀', '내정보'];
  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: '홈',
    ),
    NavigationDestination(
      icon: Icon(Icons.groups_outlined),
      selectedIcon: Icon(Icons.groups_rounded),
      label: '커뮤니티',
    ),
    NavigationDestination(
      icon: Icon(Icons.map_outlined),
      selectedIcon: Icon(Icons.map_rounded),
      label: '지도',
    ),
    NavigationDestination(
      icon: Icon(Icons.emoji_events_outlined),
      selectedIcon: Icon(Icons.emoji_events_rounded),
      label: '랭킹·팀',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
      label: '내정보',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final index = navigationShell.currentIndex;
    final currentPath = GoRouter.of(
      context,
    ).routeInformationProvider.value.uri.path;
    final isFeaturePage =
        [
          '/me/plan',
          '/me/analysis',
          '/me/ai',
          AppRoutes.weatherPage,
          AppRoutes.runningRecords,
        ].contains(currentPath) ||
        currentPath.startsWith('${AppRoutes.runningRecords}/');

    return Scaffold(
      // Ranking and profile own their headers and page state.
      appBar: isFeaturePage || index == 3 || index == 4
          ? null
          : HomeAppBar(index: index),
      body: ProfileScrollRequest(
        count: _profileScrollRequest,
        child: navigationShell,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        animationDuration: const Duration(milliseconds: 220),
        onDestinationSelected: (i) {
          navigationShell.goBranch(
            i,
            initialLocation: i == navigationShell.currentIndex,
          );
          if (i == 4) setState(() => _profileScrollRequest++);
        },
        destinations: _destinations,
      ),
    );
  }
}

/// Signals an explicit bottom-navigation tap without resetting profile state.
class ProfileScrollRequest extends InheritedWidget {
  const ProfileScrollRequest({
    super.key,
    required this.count,
    required super.child,
  });

  final int count;

  static int of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ProfileScrollRequest>()
          ?.count ??
      0;

  @override
  bool updateShouldNotify(ProfileScrollRequest oldWidget) =>
      count != oldWidget.count;
}

/// Shared appearance and account/theme actions for the main tabs.
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({
    super.key,
    required this.index,
    this.onRankingRefresh,
    this.showRankingRefresh = true,
    this.title,
    this.bottom,
  });

  final int index;
  final VoidCallback? onRankingRefresh;
  final bool showRankingRefresh;
  final Widget? title;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(62.0 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    final isDark = app.themeMode == ThemeMode.dark;
    return AppBar(
      title:
          title ??
          Text(
            _HomeShellState._titles[index],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: -0.45,
            ),
          ),
      centerTitle: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      bottom: bottom,
      actions: [
        if (app.members.profile != null && !app.members.isOperator)
          const NotificationBell(),
        if (index != 3 && app.members.sharedMode)
          IconButton(
            tooltip: '공용 데이터 새로고침',
            onPressed: app.members.busy
                ? null
                : () async {
                    final ok = await app.members.refresh();
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(app.members.error ?? '새로고침에 실패했어요.'),
                        ),
                      );
                    }
                  },
            icon: const Icon(Icons.refresh),
          ),
        if (index == 0)
          IconButton(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
            padding: EdgeInsets.zero,
            tooltip: '실시간 운동 날씨',
            onPressed: () => context.go(AppRoutes.weatherPage),
            icon: const Icon(Icons.cloud_outlined),
          ),
        if (app.members.profile?.isDemo == true)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Text('DEMO', style: TextStyle(fontSize: 11)),
          ),
        if (index == 0)
          IconButton(
            key: const Key('home-qr-attendance'),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
            padding: EdgeInsets.zero,
            tooltip: 'QR 운동 인증',
            onPressed: () => context.push(AppRoutes.qrAttendance),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        if (index == 4)
          IconButton(
            tooltip: '설정',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        if (index == 3 && showRankingRefresh)
          IconButton(
            key: const Key('ranking-refresh'),
            tooltip: '랭킹 새로고침',
            onPressed: onRankingRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
          padding: EdgeInsets.zero,
          tooltip: isDark ? '라이트 모드' : '다크 모드',
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
          onPressed: () => context.read<AppState>().toggleTheme(),
        ),
        const SizedBox(width: 5),
      ],
    );
  }
}
