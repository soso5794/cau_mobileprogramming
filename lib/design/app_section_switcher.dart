import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// A shared, compact selector for the primary sections inside a screen.
/// Keeps community, profile, ranking and QR navigation visually consistent.
class SectionTabOption {
  const SectionTabOption({required this.label, this.icon, this.key});

  final String label;
  final IconData? icon;
  final Key? key;
}

class AppSectionSwitcher extends StatelessWidget {
  const AppSectionSwitcher({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
    this.height = 46,
  });

  final List<SectionTabOption> options;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final safeIndex = selectedIndex.clamp(0, options.length - 1);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: scheme.outlineVariant.withAlpha(170)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < options.length; index++)
            Expanded(
              child: _SectionTab(
                option: options[index],
                selected: index == safeIndex,
                height: height,
                onTap: () => onSelected(index),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({
    required this.option,
    required this.selected,
    required this.height,
    required this.onTap,
  });

  final SectionTabOption option;
  final bool selected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? Colors.white : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(option.label),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: option.key,
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              constraints: BoxConstraints(minHeight: height),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? scheme.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: scheme.primary.withAlpha(38),
                          blurRadius: 9,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (option.icon != null) ...[
                        Icon(option.icon, size: 18, color: foreground),
                        const SizedBox(width: 6),
                      ],
                      AppText(
                        option.label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
