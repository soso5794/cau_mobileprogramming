import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../routing/app_routes.dart';
import '../notifications/notification_screen.dart';
import '../design/tab_scroll_to_top.dart';
import '../design/app_header.dart';

/// 앱 전체에서 유지되는 5개 기본 탭: 홈·커뮤니티·지도·랭킹·팀·내정보.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  List<int> _scrollRequests = List.filled(5, 0);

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
      // In short ranking viewports, keep the scroll/touch area above the
      // floating bar rather than letting the bar cover most of the list.
      extendBody:
          !isFeaturePage &&
          (index != 3 || MediaQuery.sizeOf(context).height >= 400),
      extendBodyBehindAppBar: !isFeaturePage && index < 3,
      // Ranking and profile own their headers and page state.
      appBar: isFeaturePage || index == 3 || index == 4
          ? null
          : HomeAppBar(index: index, showBackground: index != 1),
      body: TabScrollRequest(counts: _scrollRequests, child: navigationShell),
      bottomNavigationBar: _GlassNavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) {
          navigationShell.goBranch(
            i,
            initialLocation: i == navigationShell.currentIndex,
          );
          setState(() {
            _scrollRequests = [..._scrollRequests];
            _scrollRequests[i]++;
          });
        },
        destinations: _destinations,
      ),
    );
  }
}

/// A floating capsule with real backdrop blur, retaining Material navigation
/// semantics, destinations, keyboard focus and the existing tab callbacks.
class _GlassNavigationBar extends StatelessWidget {
  const _GlassNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(44));
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final largeLabels = MediaQuery.textScalerOf(context).scale(12) > 15;
    final horizontalInset = narrow || largeLabels ? 8.0 : 36.0;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(horizontalInset, 4, horizontalInset, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: Colors.white.withValues(alpha: 0.58),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.85),
                    width: 1.2,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth / destinations.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          left: width * selectedIndex + 3,
                          top: 4,
                          bottom: 4,
                          width: width - 6,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(40),
                              ),
                            ),
                          ),
                        ),
                        NavigationBarTheme(
                          data: NavigationBarTheme.of(context).copyWith(
                            iconTheme: const WidgetStatePropertyAll(
                              IconThemeData(size: 24, color: Color(0xFF111111)),
                            ),
                            labelTextStyle: WidgetStateProperty.resolveWith(
                              (states) => TextStyle(
                                fontSize: 11,
                                color: const Color(0xFF111111),
                                fontWeight:
                                    states.contains(WidgetState.selected)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          child: NavigationBar(
                            height: largeLabels ? 72 : 56,
                            backgroundColor: Colors.transparent,
                            surfaceTintColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            elevation: 0,
                            indicatorColor: Colors.transparent,
                            labelPadding: EdgeInsets.zero,
                            labelBehavior:
                                NavigationDestinationLabelBehavior.alwaysShow,
                            selectedIndex: selectedIndex,
                            animationDuration: duration,
                            onDestinationSelected: onDestinationSelected,
                            destinations: destinations,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    this.showBackground = true,
  });

  final int index;
  final VoidCallback? onRankingRefresh;
  final bool showRankingRefresh;
  final Widget? title;
  final PreferredSizeWidget? bottom;
  final bool showBackground;

  @override
  Size get preferredSize =>
      Size.fromHeight(62.0 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return AppBar(
      title:
          title ??
          Text(
            _HomeShellState._titles[index],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.45,
            ),
          ),
      centerTitle: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      forceMaterialTransparency: true,
      flexibleSpace: showBackground
          ? const AppHeaderSurface(child: SizedBox.expand())
          : null,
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
        const SizedBox(width: 5),
      ],
    );
  }
}
