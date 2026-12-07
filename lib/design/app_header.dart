import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// One continuous surface for a title bar and its fixed navigation controls.
class AppHeaderSurface extends StatelessWidget {
  const AppHeaderSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .45, 1],
              colors: [
                surface.withValues(alpha: .95),
                surface.withValues(alpha: .92),
                surface.withValues(alpha: .88),
              ],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Measures fixed controls before laying out the list beneath them, so changes
/// in text size or selected controls reserve the correct scroll reveal inset.
class AppHeaderBody extends StatelessWidget {
  const AppHeaderBody({super.key, required this.header, required this.body});

  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
    delegate: _HeaderLayout(),
    children: [
      LayoutId(
        id: _Slot.body,
        child: LayoutBuilder(
          builder: (context, constraints) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: MediaQuery.paddingOf(
                context,
              ).copyWith(top: (constraints as _HeaderConstraints).headerHeight),
            ),
            child: body,
          ),
        ),
      ),
      LayoutId(
        id: _Slot.header,
        child: AppHeaderSurface(
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(bottom: false, child: header),
          ),
        ),
      ),
    ],
  );
}

enum _Slot { body, header }

class _HeaderLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final header = layoutChild(
      _Slot.header,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    positionChild(_Slot.header, Offset.zero);
    layoutChild(_Slot.body, _HeaderConstraints(size, header.height));
    positionChild(_Slot.body, Offset.zero);
  }

  @override
  bool shouldRelayout(_HeaderLayout oldDelegate) => false;
}

class _HeaderConstraints extends BoxConstraints {
  _HeaderConstraints(Size size, this.headerHeight)
    : super.tightFor(width: size.width, height: size.height);

  final double headerHeight;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _HeaderConstraints &&
      other.headerHeight == headerHeight;

  @override
  int get hashCode => Object.hash(super.hashCode, headerHeight);
}
