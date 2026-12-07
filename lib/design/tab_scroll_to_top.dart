import 'dart:async';

import 'package:flutter/material.dart';

/// Counts explicit bottom-navigation taps separately for each destination.
class TabScrollRequest extends InheritedWidget {
  const TabScrollRequest({
    super.key,
    required this.counts,
    required super.child,
  });

  final List<int> counts;

  static int of(BuildContext context, int tabIndex) =>
      context
          .dependOnInheritedWidgetOfExactType<TabScrollRequest>()
          ?.counts[tabIndex] ??
      0;

  @override
  bool updateShouldNotify(TabScrollRequest oldWidget) =>
      counts != oldWidget.counts;
}

void scrollTabToTop(ScrollController controller, BuildContext context) {
  for (final position in controller.positions.toList()) {
    if (!position.hasContentDimensions) continue;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(position.minScrollExtent);
    } else {
      unawaited(
        position.animateTo(
          position.minScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }
}

/// Gives the active vertical list a controller without resetting its contents.
class TabScrollToTop extends StatefulWidget {
  const TabScrollToTop({
    super.key,
    required this.tabIndex,
    this.active = true,
    required this.child,
  });

  final int tabIndex;
  final bool active;
  final Widget child;

  @override
  State<TabScrollToTop> createState() => _TabScrollToTopState();
}

class _TabScrollToTopState extends State<TabScrollToTop> {
  final _scroll = ScrollController();
  int? _lastRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final request = TabScrollRequest.of(context, widget.tabIndex);
    if (_lastRequest != null && request != _lastRequest && widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active && request == _lastRequest) {
          scrollTabToTop(_scroll, context);
        }
      });
    }
    _lastRequest = request;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _scroll,
    automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
    child: widget.child,
  );
}
