import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/sport_icons.dart';

/// Shared sport selector for group discovery and profile-based mate matching.
/// The existing class name and selection keys are retained for callers/tests.
class SportPhotoStrip extends StatelessWidget {
  const SportPhotoStrip({
    super.key,
    required this.sports,
    required this.selected,
    required this.onSelected,
    required this.keyPrefix,
    this.compact = false,
  });

  final List<String> sports;
  final String? selected;
  final ValueChanged<String> onSelected;
  final String keyPrefix;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final displaySports = sportsInDisplayOrder(sports);
    final scheme = Theme.of(context).colorScheme;
    final stripHeight = compact ? 76.0 : 106.0;
    final cardWidth = compact ? 92.0 : 104.0;
    final iconSize = compact ? 29.0 : 40.0;
    final labelSize = compact ? 14.0 : 15.0;

    return SizedBox(
      height: stripHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: displaySports.length,
        separatorBuilder: (_, _) => SizedBox(width: compact ? 8 : 10),
        itemBuilder: (context, index) {
          final sport = displaySports[index];
          final active = selected == sport;
          final running = sport == '런닝' || sport == '러닝';
          final tint = sportColor(running ? '런닝' : sport);
          final foreground = active ? sportSelectionForeground(tint) : tint;
          final label = running ? '러닝' : sport;
          return Semantics(
            button: true,
            selected: active,
            label: context.tr(label),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('$keyPrefix-$sport'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => onSelected(sport),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: cardWidth,
                  decoration: BoxDecoration(
                    color: active ? tint : scheme.surfaceContainerLow,
                    border: Border.all(
                      color: active ? tint : scheme.outlineVariant,
                      width: active ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (running)
                                RunningShoeIcon(
                                  size: iconSize,
                                  color: foreground,
                                )
                              else
                                Icon(
                                  sportIcon(sport),
                                  size: iconSize,
                                  color: foreground,
                                ),
                              SizedBox(height: compact ? 3 : 5),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AppText(
                                    label,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: active
                                          ? foreground
                                          : scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                      fontSize: labelSize,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (active)
                        Positioned(
                          right: 5,
                          top: 5,
                          child: Icon(
                            Icons.check_circle,
                            color: foreground,
                            size: 15,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A local vector shoe; no photo, emoji, new dependency or font is needed.
class RunningShoeIcon extends StatelessWidget {
  const RunningShoeIcon({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _RunningShoePainter(color));
}

class _RunningShoePainter extends CustomPainter {
  const _RunningShoePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.7
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final upper = Path()
      ..moveTo(4, 31)
      ..lineTo(7, 16)
      ..quadraticBezierTo(8, 13, 12, 16)
      ..lineTo(17, 20)
      ..lineTo(22, 12)
      ..quadraticBezierTo(23, 10, 26, 14)
      ..lineTo(34, 25)
      ..quadraticBezierTo(37, 28, 42, 29)
      ..quadraticBezierTo(46, 30, 45, 35)
      ..lineTo(5, 35)
      ..quadraticBezierTo(3, 35, 4, 31)
      ..close();
    canvas.drawPath(upper, outline);
    final sole = Path()
      ..moveTo(4, 35)
      ..lineTo(4, 39)
      ..quadraticBezierTo(5, 41, 9, 41)
      ..lineTo(39, 41)
      ..quadraticBezierTo(45, 41, 45, 35);
    canvas.drawPath(sole, outline);
    canvas.drawLine(const Offset(24, 19), const Offset(28, 17), outline);
    canvas.drawLine(const Offset(28, 24), const Offset(32, 22), outline);
    canvas.drawLine(const Offset(32, 28), const Offset(35, 26), outline);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RunningShoePainter oldDelegate) =>
      oldDelegate.color != color;
}
