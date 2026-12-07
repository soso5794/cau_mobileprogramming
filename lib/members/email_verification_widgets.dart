import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/app_state.dart';
import 'email_verification.dart';
import 'member_models.dart';
import 'member_widgets.dart';

/// Collects a code without claiming verification before the server accepts it.
class EmailCodeField extends StatefulWidget {
  const EmailCodeField({
    super.key,
    required this.email,
    required this.onChanged,
    this.forSignup = false,
  });
  final bool forSignup;
  final TextEditingController email;
  final ValueChanged<EmailProof?> onChanged;
  @override
  State<EmailCodeField> createState() => _EmailCodeFieldState();
}

class _EmailCodeFieldState extends State<EmailCodeField> {
  final _code = TextEditingController();
  Timer? _timer;
  EmailChallenge? _challenge;
  DateTime? _expires, _retryAt;
  String? _error;
  late String _email;
  bool _sending = false;
  int _generation = 0;
  int _remaining(DateTime? until) => until == null
      ? 0
      : (until.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(
          0,
          3600,
        );

  @override
  void initState() {
    super.initState();
    _email = MemberValidation.normalizeEmail(widget.email.text);
    widget.email.addListener(_emailChanged);
    _code.addListener(_emit);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_challenge != null && _remaining(_expires) == 0) {
        _challenge = null;
        _error = '인증번호가 만료됐어요. 새 번호를 요청해주세요.';
        widget.onChanged(null);
      }
      if (mounted && (_expires != null || _retryAt != null)) setState(() {});
    });
  }

  void _emailChanged() {
    final email = MemberValidation.normalizeEmail(widget.email.text);
    if (email == _email) return;
    _email = email;
    _generation++;
    _challenge = null;
    _expires = null;
    _retryAt = null;
    _error = null;
    _code.clear();
    widget.onChanged(null);
    setState(() {});
  }

  void _emit() {
    final challenge = _challenge;
    widget.onChanged(
      challenge != null &&
              _remaining(_expires) > 0 &&
              RegExp(r'^\d{6}$').hasMatch(_code.text)
          ? EmailProof(
              email: _email,
              challengeId: challenge.id,
              code: _code.text,
            )
          : null,
    );
  }

  Future<void> _send() async {
    final error = MemberValidation.email(_email);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final generation = _generation;
    final email = _email;
    final vm = context.read<AppState>().members;
    setState(() {
      _sending = true;
      _challenge = null;
      _expires = null;
      _error = null;
      _retryAt = DateTime.now().add(const Duration(seconds: 60));
    });
    _code.clear();
    widget.onChanged(null);
    final challenge = await vm.requestEmailVerification(
      email,
      forSignup: widget.forSignup,
    );
    if (!mounted) return;
    if (generation != _generation) vm.clearError();
    setState(() {
      _sending = false;
      if (generation != _generation) return;
      if (challenge != null) {
        _challenge = challenge;
        _expires = DateTime.now().add(
          Duration(seconds: challenge.expiresInSeconds),
        );
        _retryAt = DateTime.now().add(
          Duration(seconds: challenge.retryAfterSeconds),
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.email.removeListener(_emailChanged);
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AppState>().members.busy;
    final retry = _remaining(_retryAt);
    final remaining = _remaining(_expires);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('email-send-code'),
          onPressed: busy || _sending || retry > 0 ? null : _send,
          icon: const Icon(Icons.mark_email_read_outlined),
          label: AppText(
            _sending
                ? '메일 보내는 중…'
                : retry > 0
                ? '$retry초 후 재전송 가능'
                : _expires == null
                ? '이메일 인증번호 받기'
                : '인증번호 다시 받기',
          ),
        ),
        if (_error != null)
          AppText(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (_challenge != null) ...[
          const SizedBox(height: 8),
          AppText('$_email 주소로 인증번호를 보냈어요. 스팸함도 확인해주세요.'),
          const SizedBox(height: 8),
          TextFormField(
            errorBuilder: (context, error) => AppText(error),
            key: const Key('email-verification-code'),
            controller: _code,
            enabled: !busy,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: memberInput(context, '인증번호 6자리', hint: '메일에 적힌 번호'),
          ),
          AppText(
            '남은 시간 ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')} · 재전송하면 이전 번호는 사용할 수 없어요.',
          ),
        ],
      ],
    );
  }
}

Future<void> showEmailVerificationDialog(
  BuildContext context, {
  required String email,
  required String title,
  required String description,
  required Future<bool> Function(EmailProof) onSubmit,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _EmailVerificationDialog(
    email: email,
    title: title,
    description: description,
    onSubmit: onSubmit,
  ),
);

class _EmailVerificationDialog extends StatefulWidget {
  const _EmailVerificationDialog({
    required this.email,
    required this.title,
    required this.description,
    required this.onSubmit,
  });
  final String email, title, description;
  final Future<bool> Function(EmailProof) onSubmit;
  @override
  State<_EmailVerificationDialog> createState() =>
      _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<_EmailVerificationDialog> {
  late final _email = TextEditingController(text: widget.email);
  EmailProof? _proof;
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    return PopScope(
      canPop: !vm.busy,
      child: AlertDialog(
        title: AppText(widget.title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(widget.description),
                const SizedBox(height: 12),
                AppText(widget.email),
                EmailCodeField(
                  email: _email,
                  onChanged: (proof) => setState(() => _proof = proof),
                ),
                MemberError(vm),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: vm.busy ? null : () => Navigator.pop(context),
            child: const AppText('취소'),
          ),
          FilledButton(
            onPressed: vm.busy || _proof == null
                ? null
                : () async {
                    final ok = await widget.onSubmit(_proof!);
                    if (ok && context.mounted) Navigator.pop(context);
                  },
            child: AppText(vm.busy ? '확인 중…' : '인증하고 계속'),
          ),
        ],
      ),
    );
  }
}
