import 'package:flutter/material.dart';

import '../models/sport_icons.dart';

/// The caller decides which sports are available. Future sports without an
/// asset remain selectable with an icon fallback, instead of a broken photo.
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

  static const _images = {
    '농구': 'basketball',
    '런닝': 'running',
    '축구': 'soccer',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stripHeight = compact ? 112.0 : 150.0;
    final cardWidth = compact ? 92.0 : 112.0;
    final iconSize = compact ? 38.0 : 48.0;
    final labelSize = compact ? 14.0 : 17.0;

    return SizedBox(
      height: stripHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: sports.length,
        separatorBuilder: (_, _) => SizedBox(width: compact ? 8 : 10),
        itemBuilder: (context, index) {
          final sport = sports[index];
          final active = selected == sport;
          final image = _images[sport];

          Widget fallback() => ColoredBox(
                color: scheme.primaryContainer,
                child: Icon(
                  sportIcon(sport),
                  size: iconSize,
                  color: scheme.onPrimaryContainer,
                ),
              );

          return Semantics(
            button: true,
            selected: active,
            label: sport,
            child: InkWell(
              key: Key('$keyPrefix-$sport'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelected(sport),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: cardWidth,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: active ? scheme.primary : Colors.transparent,
                    width: 3,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: scheme.primary.withAlpha(38),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                padding: const EdgeInsets.all(2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (image == null)
                        fallback()
                      else
                        Image.asset(
                          'assets/sports/$image.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallback(),
                        ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black87],
                            stops: [.45, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: compact ? 7 : 10,
                        child: Text(
                          sport == '런닝' ? '러닝' : sport,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: labelSize,
                          ),
                        ),
                      ),
                      if (active)
                        const Positioned(
                          right: 5,
                          top: 5,
                          child: Icon(
                            Icons.check_circle,
                            color: Colors.white,
                            size: 18,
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
