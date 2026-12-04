import 'package:flutter/material.dart';
import '../models/sport_icons.dart';

/// The caller decides which sports are available. Future sports without an
/// asset remain selectable with an icon fallback, instead of a broken photo.
class SportPhotoStrip extends StatelessWidget {
  const SportPhotoStrip({super.key, required this.sports, required this.selected, required this.onSelected, required this.keyPrefix});
  final List<String> sports;
  final String? selected;
  final ValueChanged<String> onSelected;
  final String keyPrefix;
  static const _images = {'농구': 'basketball', '런닝': 'running', '축구': 'soccer'};

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(height: 150, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: sports.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        final sport = sports[index];
        final active = selected == sport;
        final image = _images[sport];
        Widget fallback() => ColoredBox(color: scheme.primaryContainer, child: Icon(sportIcon(sport), size: 48, color: scheme.onPrimaryContainer));
        return Semantics(button: true, selected: active, label: sport, child: InkWell(
          key: Key('$keyPrefix-$sport'),
          borderRadius: BorderRadius.circular(13),
          onTap: () => onSelected(sport),
          child: Container(
            width: 112,
            decoration: BoxDecoration(border: Border.all(color: active ? scheme.primary : Colors.transparent, width: 3), borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.all(2),
            child: ClipRRect(borderRadius: BorderRadius.circular(9), child: Stack(fit: StackFit.expand, children: [
              if (image == null) fallback() else Image.asset('assets/sports/$image.jpg', fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback()),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87], stops: [.45, 1]))),
              Positioned(left: 4, right: 4, bottom: 10, child: Text(sport == '런닝' ? '러닝' : sport, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))),
              if (active) const Positioned(right: 5, top: 5, child: Icon(Icons.check_circle, color: Colors.white)),
            ])),
          ),
        ));
      },
    ));
  }
}
