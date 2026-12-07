import 'package:exercise_assist/l10n/app_localizations.dart';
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
  List<NavigationDestination> _destinations(BuildContext context) => [
    NavigationDestination(
      icon: const Icon(Icons.home_outlined),
      selectedIcon: const Icon(Icons.home_rounded),
      label: context.tr('홈'),
    ),
    NavigationDestination(
      icon: const Icon(Icons.groups_outlined),
      selectedIcon: const Icon(Icons.groups_rounded),
      label: context.tr('커뮤니티'),
    ),
    NavigationDestination(
      icon: const Icon(Icons.map_outlined),
      selectedIcon: const Icon(Icons.map_rounded),
      label: context.tr('지도'),
    ),
    NavigationDestination(
      icon: const Icon(Icons.emoji_events_outlined),
      selectedIcon: const Icon(Icons.emoji_events_rounded),
      label: context.tr('랭킹·팀'),
    ),
    NavigationDestination(
      icon: const Icon(Icons.person_outline_rounded),
      selectedIcon: const Icon(Icons.person_rounded),
      label: context.tr('내정보'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final index = navigationShell.currentIndex;
    final currentLocation = GoRouter.of(
      context,
    ).routeInformationProvider.value.uri;
    final currentPath = currentLocation.path;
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
        location: currentLocation,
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
        destinations: _destinations(context),
      ),
    );
  }
}

/// A floating capsule with real backdrop blur, retaining Material navigation
/// semantics, destinations, keyboard focus and the existing tab callbacks.
class _GlassNavigationBar extends StatefulWidget {
  const _GlassNavigationBar({
    required this.selectedIndex,
    required this.location,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final Uri location;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  State<_GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<_GlassNavigationBar>
    with SingleTickerProviderStateMixin {
  final _indicatorKey = GlobalKey();
  final _pointers = <int>{};
  late final AnimationController _position;
  double? _dragStartX;
  double? _dragOrigin;
  double? _dragPosition;

  @override
  void initState() {
    super.initState();
    _position = AnimationController.unbounded(
      vsync: this,
      value: widget.selectedIndex.toDouble(),
    )..addListener(() => setState(() {}));
  }

  void _alignIndicator(int index) {
    _position.animateTo(
      index.toDouble(),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _clearDrag() {
    _dragStartX = null;
    _dragOrigin = null;
    _dragPosition = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A resize, rotation or text-scale change invalidates pointer geometry.
    _clearDrag();
    _alignIndicator(widget.selectedIndex);
  }

  @override
  void didUpdateWidget(_GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.location != widget.location ||
        oldWidget.destinations.length != widget.destinations.length) {
      _clearDrag();
      _alignIndicator(widget.selectedIndex);
    }
  }

  void _dragDown(DragDownDetails details, double width) {
    _clearDrag();
    final indicator =
        _indicatorKey.currentContext?.findRenderObject() as RenderBox?;
    if (indicator == null || width <= 0) return;
    final pill = RRect.fromRectAndRadius(
      Offset.zero & indicator.size,
      const Radius.circular(40),
    );
    if (!pill.contains(indicator.globalToLocal(details.globalPosition))) return;
    _dragStartX = details.globalPosition.dx;
    // Start at the painted position, even during a tap's slide animation.
    _dragOrigin = _position.value;
    _position.stop();
  }

  void _moveDrag(Offset position, double width) {
    if (_dragStartX == null || _dragOrigin == null) return;
    _dragPosition = (_dragOrigin! + (position.dx - _dragStartX!) / width).clamp(
      0.0,
      (widget.destinations.length - 1).toDouble(),
    );
    _position.value = _dragPosition!;
  }

  void _endDrag(DragEndDetails details) {
    final destination = _dragPosition?.round();
    _clearDrag();
    _alignIndicator(destination ?? widget.selectedIndex);
    if (destination != null && destination != widget.selectedIndex) {
      widget.onDestinationSelected(destination);
    }
  }

  void _cancelDrag() {
    _clearDrag();
    _alignIndicator(widget.selectedIndex);
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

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
                    final width =
                        constraints.maxWidth / widget.destinations.length;
                    return Listener(
                      onPointerDown: (event) {
                        _pointers.add(event.pointer);
                        if (_pointers.length > 1) _cancelDrag();
                      },
                      onPointerUp: (event) => _pointers.remove(event.pointer),
                      // An accepted Flutter drag can also end on pointer cancel.
                      onPointerCancel: (event) {
                        _pointers.remove(event.pointer);
                        _cancelDrag();
                      },
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        onHorizontalDragDown: (details) =>
                            _dragDown(details, width),
                        onHorizontalDragStart: (details) =>
                            _moveDrag(details.globalPosition, width),
                        onHorizontalDragUpdate: (details) =>
                            _moveDrag(details.globalPosition, width),
                        onHorizontalDragEnd: _endDrag,
                        onHorizontalDragCancel: _cancelDrag,
                        child: Stack(
                          children: [
                            Positioned(
                              key: const ValueKey('main-tab-indicator'),
                              left: width * _position.value + 3,
                              top: 4,
                              bottom: 4,
                              width: width - 6,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  key: _indicatorKey,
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
                                  IconThemeData(
                                    size: 24,
                                    color: Color(0xFF111111),
                                  ),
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
                                    NavigationDestinationLabelBehavior
                                        .alwaysShow,
                                selectedIndex: widget.selectedIndex,
                                animationDuration: duration,
                                onDestinationSelected:
                                    widget.onDestinationSelected,
                                destinations: widget.destinations,
                              ),
                            ),
                          ],
                        ),
                      ),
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
          AppText(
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
            tooltip: context.tr('공용 데이터 새로고침'),
            onPressed: app.members.busy
                ? null
                : () async {
                    final ok = await app.members.refresh();
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: AppText(app.members.error ?? '새로고침에 실패했어요.'),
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
            tooltip: context.tr('실시간 운동 날씨'),
            onPressed: () => context.go(AppRoutes.weatherPage),
            icon: const Icon(Icons.cloud_outlined),
          ),
        if (app.members.profile?.isDemo == true)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: AppText('DEMO', style: TextStyle(fontSize: 11)),
          ),
        if (index == 0)
          IconButton(
            key: const Key('home-qr-attendance'),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
            padding: EdgeInsets.zero,
            tooltip: context.tr('QR 운동 인증'),
            onPressed: () => context.push(AppRoutes.qrAttendance),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        if (index == 4)
          IconButton(
            tooltip: context.tr('설정'),
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        if (index == 3 && showRankingRefresh)
          IconButton(
            key: const Key('ranking-refresh'),
            tooltip: context.tr('랭킹 새로고침'),
            onPressed: onRankingRefresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        const SizedBox(width: 5),
      ],
    );
  }
}
