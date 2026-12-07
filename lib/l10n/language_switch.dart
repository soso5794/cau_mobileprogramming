import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../models/app_state.dart';
import '../ai/ai_settings.dart';
import 'app_language.dart';
import 'app_localizations.dart';

/// The same direct language selector on login and in account settings.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final controller = AppLanguageScope.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Semantics(
      label: context.tr('앱 언어'),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.all(compact ? 2 : 3),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(compact ? 13 : 16),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 2,
          children: [
            for (final entry in const {'ko': '한국어', 'en': 'English'}.entries)
              _LanguageOption(
                code: entry.key,
                label: compact && scale > 1.3
                    ? (entry.key == 'ko' ? 'KO' : 'EN')
                    : entry.value,
                controller: controller,
                compact: compact,
              ),
          ],
        ),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.code,
    required this.label,
    required this.controller,
    required this.compact,
  });
  final String code, label;
  final AppLanguageController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final selected = controller.locale.languageCode == code;
    return Semantics(
      selected: selected,
      label: code == 'ko' ? '한국어' : 'English',
      child: TextButton(
        key: Key('app-language-$code'),
        style: TextButton.styleFrom(
          backgroundColor: selected
              ? AppTheme.selectionLime
              : Colors.transparent,
          foregroundColor: selected ? AppTheme.seed : const Color(0xFF616161),
          minimumSize: const Size(44, 44),
          tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 18,
            vertical: compact ? 5 : 8,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 10 : 12),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: compact ? 12 : 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        onPressed: controller.saving
            ? null
            : () async {
                final saved = await controller.select(code);
                if (!context.mounted) return;
                if (saved) {
                  final app = Provider.of<AppState?>(context, listen: false);
                  if (app == null) return;
                  await app.aiSettings.load();
                  if (!context.mounted) return;
                  final aiSaved = await app.aiSettings.save(
                    app.aiSettings.settings.copyWith(
                      language: code == 'en'
                          ? AiReplyLanguage.english
                          : AiReplyLanguage.korean,
                    ),
                  );
                  if (!context.mounted || aiSaved) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: AppText(
                        '앱 언어는 변경했지만 AI 응답 언어를 저장하지 못했어요. AI 설정에서 다시 시도해주세요.',
                      ),
                    ),
                  );
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: AppText('언어를 저장하지 못했어요. 다시 시도해주세요.')),
                );
              },
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check, size: compact ? 12 : 16),
                SizedBox(width: compact ? 3 : 6),
              ],
              // Native names remain identifiable in either language.
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}
