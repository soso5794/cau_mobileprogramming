import 'package:flutter/material.dart';

/// Category pills are shared by the two community modes. Uses the app theme.
class CommunityCategories extends StatelessWidget {
  const CommunityCategories({super.key, required this.showMates, required this.onChanged});
  final bool showMates;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final mates in [false, true]) ...[
          if (mates) const SizedBox(width: 8),
          Flexible(child: Semantics(
            selected: showMates == mates,
            child: TextButton(
              key: Key(mates ? 'community-category-mates' : 'community-category-groups'),
              onPressed: () => onChanged(mates),
              style: TextButton.styleFrom(
                backgroundColor: showMates == mates ? colors.primary : colors.surfaceContainerHighest,
                foregroundColor: showMates == mates ? colors.onPrimary : colors.onSurfaceVariant,
                shape: const StadiumBorder(),
                minimumSize: const Size(116, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: Text(mates ? '운동 메이트' : '모임', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          )),
        ],
      ]),
    );
  }
}

class CommunitySubtabs extends StatelessWidget {
  const CommunitySubtabs({super.key, required this.labels, required this.keys, required this.second, required this.onChanged});
  final List<String> labels;
  final List<String> keys;
  final bool second;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
        for (var i = 0; i < 2; i++)
          Expanded(child: Semantics(selected: second == (i == 1), child: TextButton(
            key: Key(keys[i]),
            onPressed: () => onChanged(i == 1),
            child: Text(labels[i], textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: second == (i == 1) ? colors.primary : colors.onSurfaceVariant)),
          ))),
      ])),
      Row(children: [for (final value in [false, true]) Expanded(child: Container(height: 3, color: second == value ? colors.primary : colors.outlineVariant))]),
    ]);
  }
}
