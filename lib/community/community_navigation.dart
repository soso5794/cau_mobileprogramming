import 'package:flutter/material.dart';

import '../design/app_section_switcher.dart';

/// Shared two-way navigation for community discovery modes.
class CommunityCategories extends StatelessWidget {
  const CommunityCategories({
    super.key,
    required this.showMates,
    required this.onChanged,
  });

  final bool showMates;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 7, 16, 5),
    child: AppSectionSwitcher(
      height: 42,
      selectedIndex: showMates ? 1 : 0,
      onSelected: (index) => onChanged(index == 1),
      options: const [
        SectionTabOption(label: '모임', icon: Icons.groups_outlined, key: Key('community-category-groups')),
        SectionTabOption(label: '운동 메이트', icon: Icons.person_search_outlined, key: Key('community-category-mates')),
      ],
    ),
  );
}

/// Shared subtabs for community and mate-matching pages.
class CommunitySubtabs extends StatelessWidget {
  const CommunitySubtabs({
    super.key,
    required this.labels,
    required this.keys,
    required this.second,
    required this.onChanged,
  });

  final List<String> labels;
  final List<String> keys;
  final bool second;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 1, 16, 3),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: scheme.outlineVariant.withAlpha(150)),
          ),
        ),
        child: Row(
          children: [
            for (var index = 0; index < 2; index++)
              Expanded(
                child: InkWell(
                  key: Key(keys[index]),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                  onTap: () => onChanged(index == 1),
                  child: SizedBox(
                    height: 42,
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  index == 0
                                      ? Icons.search_rounded
                                      : Icons.history_rounded,
                                  size: 17,
                                  color: (second ? index == 1 : index == 0)
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                // 좁은 화면·큰 글씨에서는 말줄임(…)으로 칸 안에 맞춘다
                                Flexible(
                                  child: Text(
                                  labels[index],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: (second ? index == 1 : index == 0)
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    fontSize: 13,
                                    fontWeight:
                                        (second ? index == 1 : index == 0)
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                  ),
                                ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 3,
                          decoration: BoxDecoration(
                            color: (second ? index == 1 : index == 0)
                                ? scheme.primary
                                : Colors.transparent,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
