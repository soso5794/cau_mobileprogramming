import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ai/ai_gateway.dart';
import '../ai/ai_settings_screen.dart';
import '../ai/openrouter_gateway.dart';
import '../models/app_state.dart';
import '../theme/app_theme.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, required this.gateway});
  final AiGateway gateway;
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<AiTurn> _messages = [
    const AiTurn(
      'Hi! I am your AI Coach. Ask me about tactics, drills, warm-ups or training plans.',
      fromUser: false,
    ),
  ];
  bool _waiting = false;
  String? _error;
  String? _lastModel;
  int _generation = 0;
  static const suggestions = [
    'What is the elevator play in basketball?',
    'Weekly running plan for a beginner',
    'Indoor workout for a rainy day',
  ];
  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  });
  Future<void> send({bool retry = false}) async {
    if (_waiting) return;
    final text = retry ? _messages.last.text : _controller.text.trim();
    if (text.isEmpty) return;
    if (text.length > 2000) {
      setState(
        () => _error = 'Please keep your question under 2,000 characters.',
      );
      return;
    }
    final owner = context.read<AppState>().loginId;
    final generation = ++_generation;
    setState(() {
      if (!retry) {
        if (_messages.length > 1 && _messages.last.fromUser) {
          _messages.removeLast();
        }
        _messages.add(AiTurn(text, fromUser: true));
      }
      _error = null;
      _waiting = true;
    });
    _controller.clear();
    bottom();
    try {
      final history = _messages.skip(1).toList();
      final reply = await widget.gateway.answer(
        history.length > 19 ? history.sublist(history.length - 19) : history,
      );
      if (!mounted ||
          generation != _generation ||
          context.read<AppState>().loginId != owner) {
        return;
      }
      setState(() {
        _messages.add(AiTurn(reply, fromUser: false));
        final g = widget.gateway;
        if (g is OpenRouterAiGateway) _lastModel = g.lastModel;
      });
    } on AiFailure catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error = 'Could not get an answer. Please try again.');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _waiting = false);
        bottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final localAi = app.usesLocalAi;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: constraints.maxHeight * 0.35,
            ),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Remembered AI settings (model · tone · length · language). Tap to change.
                  ListenableBuilder(
                    listenable: app.aiSettings,
                    builder: (context, _) => _SettingsBanner(
                      summary: app.aiSettings.settings.summary,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AiSettingsScreen(),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppText(
                            localAi
                                ? 'Offline coach (rule-based answers). Real AI needs an APK built with an OpenRouter key.'
                                : app.usesOpenRouter
                                ? 'Free OpenRouter AI. Your question and recent chat are sent; your profile and calendar are not.${_lastModel == null
                                      ? ''
                                      : _lastModel == 'offline tip'
                                      ? '\nLast answer: offline tip (online AI unavailable)'
                                      : '\nLast answer by $_lastModel'}'
                                : 'Your question and recent chat are sent to the AI server. Your profile and calendar are not.',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr('New chat'),
                          onPressed: _waiting
                              ? null
                              : () => setState(() {
                                  _messages.removeRange(1, _messages.length);
                                  _error = null;
                                  _generation++;
                                }),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              itemCount:
                  _messages.length +
                  (_waiting ? 1 : 0) +
                  (_error != null ? 1 : 0),
              itemBuilder: (c, i) {
                if (i < _messages.length) return _Bubble(message: _messages[i]);
                if (_waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: AppText('The AI Coach is typing…'),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    if (_messages.last.fromUser)
                      TextButton.icon(
                        key: const Key('ai-retry'),
                        onPressed: () => send(retry: true),
                        icon: const Icon(Icons.replay),
                        label: const AppText('Try again'),
                      ),
                  ],
                );
              },
            ),
          ),
          SizedBox(
            height:
                56 +
                (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 100),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final q in suggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: AppText(q),
                      onPressed: _waiting
                          ? null
                          : () {
                              _controller.text = q;
                              send();
                            },
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('ai-input'),
                      controller: _controller,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      decoration: appInputDecoration(
                        context,
                        hint: 'Ask about your workout',
                        icon: Icons.chat_bubble_outline_rounded,
                      ).copyWith(counterText: ''),
                      onSubmitted: (_) => send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('ai-send'),
                    tooltip: context.tr('Send question'),
                    onPressed: _waiting ? null : () => send(),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final AiTurn message;

  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.fromUser;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const big = Radius.circular(18);
    const small = Radius.circular(4);

    final bubble = Flexible(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: isUser
              ? const LinearGradient(
                  colors: [AppTheme.gradientStart, AppTheme.gradientEnd],
                )
              : null,
          color: isUser
              ? null
              : (isDark ? scheme.surfaceContainerHigh : Colors.white),
          borderRadius: BorderRadius.only(
            topLeft: isUser ? big : small,
            topRight: isUser ? small : big,
            bottomLeft: big,
            bottomRight: big,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withAlpha(12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: AppText(
          message.text,
          translate: !isUser,
          style: TextStyle(color: isUser ? Colors.white : null, height: 1.4),
        ),
      ),
    );

    final avatar = CircleAvatar(
      radius: 17,
      backgroundColor: isUser ? scheme.secondaryContainer : scheme.primary,
      foregroundColor: isUser ? scheme.onSecondaryContainer : scheme.onPrimary,
      child: isUser
          ? const Icon(Icons.person_rounded, size: 20)
          : const Icon(Icons.smart_toy_rounded, size: 20),
    );

    return Row(
      mainAxisAlignment: isUser
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: isUser
          ? [
              const SizedBox(width: 48),
              bubble,
              const SizedBox(width: 8),
              avatar,
            ]
          : [
              avatar,
              const SizedBox(width: 8),
              bubble,
              const SizedBox(width: 48),
            ],
    );
  }
}

/// Shows the saved AI settings on the chat screen (requirement: a screen that
/// remembers the user's AI settings) and opens the settings editor.
class _SettingsBanner extends StatelessWidget {
  const _SettingsBanner({required this.summary, required this.onTap});
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('ai-settings-banner'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(Icons.tune_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: AppText(
                    summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AppText(
                  'Edit',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
