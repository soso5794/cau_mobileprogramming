import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/sport_icons.dart';
import 'workout_qr_session.dart';

/// Only a presentation of the existing issued session. Never creates a new QR,
/// verifies attendance, or grants XP by itself.
class WorkoutQrTicket extends StatelessWidget {
  const WorkoutQrTicket({super.key, required this.session});
  final WorkoutQrSession session;
  static const _images = {'농구': 'basketball', '런닝': 'running', '축구': 'soccer'};
  String _clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = session.matchAt.toLocal();
    final issue = session.validateForQr();
    final image = _images[session.sport];
    return ClipPath(
      clipper: const _TicketClipper(),
      child: ColoredBox(
        color: scheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Row(
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppText(
                      '운동 Assist · 운동 인증',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image != null)
                    Image.asset(
                      'assets/sports/$image.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          ColoredBox(color: scheme.primary),
                    )
                  else
                    ColoredBox(color: scheme.primary),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black12, Colors.black87],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(sportIcon(session.sport), color: Colors.white),
                        AppText(
                          '${session.sport} · ${session.teamName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 21,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    '완료한 운동 · 참가 인증용',
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppText(
                    '운동 장소',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AppText(
                    session.place,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 24,
                    runSpacing: 10,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppText('운동 일시'),
                          AppText(
                            '${date.year}.${date.month}.${date.day}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          AppText(
                            _clock(date),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppText('운동 결과'),
                          AppText(
                            session.resultLabel,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (!session.isRunning)
                    AppText('상대: ${session.opponentName}'),
                  const SizedBox(height: 8),
                  AppText('인증 완료 ${session.attendeeIds.length}명'),
                ],
              ),
            ),
            CustomPaint(
              painter: _PerforationPainter(scheme.outlineVariant),
              size: const Size(double.infinity, 16),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                children: [
                  if (issue == null) ...[
                    const AppText(
                      '참가자가 아래 QR을 스캔해 인증하세요.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: LayoutBuilder(
                        builder: (context, constraints) => QrImageView(
                          data: session.toQrPayload(),
                          version: QrVersions.auto,
                          size: constraints.maxWidth
                              .clamp(0.0, 230.0)
                              .toDouble(),
                          backgroundColor: Colors.white,
                          errorCorrectionLevel: QrErrorCorrectLevel.M,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const AppText(
                      '참가 확인 후 XP 지급 · 발급 후 48시간 유효',
                      textAlign: TextAlign.center,
                    ),
                  ] else
                    AppText(
                      issue,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.error),
                    ),
                  const SizedBox(height: 8),
                  SelectableText(
                    '인증 코드: ${session.id}',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper();
  @override
  Path getClip(Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final holes = Path();
    for (var x = 24.0; x < size.width - 12; x += 24) {
      holes.addOval(Rect.fromCircle(center: Offset(x, 0), radius: 5));
      holes.addOval(Rect.fromCircle(center: Offset(x, size.height), radius: 5));
    }
    return Path.combine(PathOperation.difference, path, holes);
  }

  @override
  bool shouldReclip(covariant _TicketClipper oldClipper) => false;
}

class _PerforationPainter extends CustomPainter {
  _PerforationPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.3;
    for (var x = 12.0; x < size.width - 12; x += 9) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + 4, size.height / 2),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter oldDelegate) =>
      oldDelegate.color != color;
}
