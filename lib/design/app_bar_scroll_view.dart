import 'package:flutter/widgets.dart';

/// Lets content pass behind an overlaid app bar while keeping revealed controls
/// below it, including keyboard focus and Scrollable.ensureVisible requests.
class AppBarScrollView extends ListView {
  AppBarScrollView({
    super.key,
    super.controller,
    super.primary,
    super.padding,
    super.children,
    super.physics,
  });

  @override
  List<Widget> buildSlivers(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).top;
    return [
      if (inset > 0)
        SliverPersistentHeader(pinned: true, delegate: _AppBarSpace(inset)),
      ...super.buildSlivers(context),
    ];
  }
}

class _AppBarSpace extends SliverPersistentHeaderDelegate {
  const _AppBarSpace(this.height);

  final double height;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => const IgnorePointer(child: SizedBox.expand());

  @override
  bool shouldRebuild(_AppBarSpace oldDelegate) => height != oldDelegate.height;
}
