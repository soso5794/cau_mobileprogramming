import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class RunningLocationMarker extends StatefulWidget {
  const RunningLocationMarker({
    super.key,
    required this.live,
    this.facingHeading,
  });
  final bool live;
  final double? facingHeading;
  @override
  State<RunningLocationMarker> createState() => _RunningLocationMarkerState();
}

class _RunningLocationMarkerState extends State<RunningLocationMarker> {
  double _turns = 0;
  bool get _hasHeading =>
      widget.facingHeading != null && widget.facingHeading!.isFinite;

  @override
  void initState() {
    super.initState();
    if (_hasHeading) _turns = widget.facingHeading! / 360;
  }

  @override
  void didUpdateWidget(RunningLocationMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hasHeading) {
      final target = widget.facingHeading! / 360;
      _turns += (target - _turns + .5) % 1 - .5;
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Semantics(
      label: context.tr(
        '${widget.live ? '현재 위치' : '마지막 확인 위치'}${_hasHeading ? ' · 휴대폰이 향하는 방향' : ''}',
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (_hasHeading)
            Positioned.fill(
              child: AnimatedRotation(
                key: const Key('running-facing-cone'),
                turns: _turns,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: const CustomPaint(painter: FacingConePainter()),
              ),
            ),
          Container(
            key: const Key('running-location-dot'),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.live ? const Color(0xFF1688FF) : Colors.blueGrey,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x441688FF),
                  blurRadius: 0,
                  spreadRadius: 8,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class FacingConePainter extends CustomPainter {
  const FacingConePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2;
    final circle = Rect.fromCircle(center: centre, radius: radius);
    final fan = Path()
      ..moveTo(centre.dx, centre.dy)
      ..arcTo(circle, -math.pi / 2 - math.pi / 6, math.pi / 3, false)
      ..close();
    canvas.drawPath(
      fan,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xA01688FF), Color(0x501688FF), Color(0x001688FF)],
          stops: [0, .55, 1],
        ).createShader(circle),
    );
  }

  @override
  bool shouldRepaint(FacingConePainter oldDelegate) => false;
}
