import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import 'ai_settings.dart';

/// Lets the user change how every AI screen behaves (requirement: a screen
/// that alters the user's AI settings). Changes are saved on the device and
/// remembered after the app restarts.
class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});
  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late final AiSettingsController _controller = context
      .read<AppState>()
      .aiSettings;
  late AiSettings _draft = _controller.settings;
  bool _saving = false;

  bool get _changed => _draft != _controller.settings;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final ok = await _controller.save(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(
            ok
                ? 'AI settings saved. All AI screens now use them.'
                : 'Could not save on this device. Your previous settings are kept.',
          ),
        ),
      );
  }

  Future<bool> _confirmDiscard() async {
    if (!_changed) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Discard changes?'),
        content: const AppText('Your AI settings changes have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Keep editing'),
          ),
          FilledButton(
            key: const Key('ai-settings-discard'),
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Discard'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) {
          setState(() => _draft = _controller.settings);
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const AppText('AI settings'),
          actions: [
            TextButton(
              key: const Key('ai-settings-reset'),
              onPressed: _saving
                  ? null
                  : () => setState(() => _draft = const AiSettings()),
              child: const AppText('Reset'),
            ),
          ],
        ),
        // Save stays visible at the bottom, whatever the scroll position.
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton.icon(
              key: const Key('ai-settings-save'),
              onPressed: _saving || !_changed ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: AppText(_changed ? 'Save settings' : 'Saved'),
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _StatusCard(
                connected: app.usesOpenRouter,
                local: app.usesLocalAi,
              ),
              const SizedBox(height: 18),
              const _Heading(
                'AI model',
                'DeepSeek V4.1 Flash is used by all AI features. Requests use the class API key and count toward its shared daily limit.',
              ),
              for (final option in aiModelOptions)
                _OptionTile(
                  key: Key('ai-model-${option.id}'),
                  title: option.label,
                  subtitle: option.description,
                  selected: _draft.model == option.id,
                  onTap: () => setState(
                    () => _draft = _draft.copyWith(model: option.id),
                  ),
                ),
              const SizedBox(height: 18),
              const _Heading('Coach style', 'How the AI talks to you.'),
              for (final tone in AiTone.values)
                _OptionTile(
                  key: Key('ai-tone-${tone.name}'),
                  title: tone.label,
                  subtitle: tone.description,
                  selected: _draft.tone == tone,
                  onTap: () =>
                      setState(() => _draft = _draft.copyWith(tone: tone)),
                ),
              const SizedBox(height: 18),
              const _Heading('Answer length', 'Short tips or full plans.'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final length in AiAnswerLength.values)
                    ChoiceChip(
                      key: Key('ai-length-${length.name}'),
                      label: AppText(length.label),
                      selected: _draft.length == length,
                      onSelected: (_) => setState(
                        () => _draft = _draft.copyWith(length: length),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AppText(
                  _draft.length.description,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 18),
              const _Heading('Reply language', 'Language of AI answers.'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final language in AiReplyLanguage.values)
                    ChoiceChip(
                      key: Key('ai-language-${language.name}'),
                      label: AppText(language.label),
                      selected: _draft.language == language,
                      onSelected: (_) => setState(
                        () => _draft = _draft.copyWith(language: language),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SwitchListTile(
                key: const Key('ai-personalize'),
                contentPadding: EdgeInsets.zero,
                title: const AppText('Personalize with my sports'),
                subtitle: const AppText(
                  'Share only your favourite sports with the AI. Email, calendar and location are never sent.',
                ),
                value: _draft.personalize,
                onChanged: (v) =>
                    setState(() => _draft = _draft.copyWith(personalize: v)),
              ),
              const SizedBox(height: 10),
              AppText(
                'Current: ${_controller.settings.summary}',
                key: const Key('ai-settings-current'),
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.connected, required this.local});
  final bool connected, local;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, title, body) = connected
        ? (
            Icons.cloud_done_outlined,
            'DeepSeek connected',
            'DeepSeek V4.1 Flash is called directly from this app through OpenRouter.',
          )
        : local
        ? (
            Icons.cloud_off_outlined,
            'Rule-based fallback',
            'This build has no OpenRouter key. AI requests use local rule-based fallback until the app is rebuilt with ai_keys.json.',
          )
        : (
            Icons.dns_outlined,
            'Local AI unavailable',
            'Add the OpenRouter key to ai_keys.json and rebuild the app.',
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  AppText(body, style: TextStyle(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        AppText(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: ListTile(
          selected: selected,
          onTap: onTap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          ),
          title: AppText(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: AppText(subtitle),
        ),
      ),
    );
  }
}
