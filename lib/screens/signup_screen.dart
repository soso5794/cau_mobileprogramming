import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../members/email_verification.dart';
import '../members/email_verification_widgets.dart';
import '../members/member_models.dart';
import '../members/member_widgets.dart';
import '../shared/input_limits.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController();
  bool _obscure = true, _agreed = false;
  bool _available = false;
  String? _agreementError;
  EmailProof? _emailProof;

  void _identityChanged(String _) {
    setState(() => _available = false);
    context.read<AppState>().members.clearError();
  }

  Future<void> _checkAvailability() async {
    final email = _email.text, nickname = _name.text;
    final vm = context.read<AppState>().members;
    setState(() => _available = false);
    final ok = await vm.checkSignupAvailability(email, nickname);
    if (!mounted) return;
    if (email != _email.text || nickname != _name.text) {
      vm.clearError();
      return;
    }
    setState(() => _available = ok);
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    final valid = _form.currentState!.validate();
    setState(() => _agreementError = _agreed ? null : '프로토타입 이용 안내를 확인해주세요.');
    if (!valid || !_agreed) return;
    setState(() => _available = false);
    await context.read<AppState>().members.signUp(
      _name.text,
      _email.text,
      _password.text,
      _agreed,
      emailProof: _emailProof,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    return MemberPage(
      title: '회원가입',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MemberHeading('계정을 만들어볼까요?', '계정을 만든 뒤 운동 프로필을 설정해요.'),
            TextFormField(
              errorBuilder: (context, error) => AppText(error),
              key: const Key('signup-name'),
              controller: _name,
              maxLength: InputLimits.nickname,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              onChanged: _identityChanged,
              validator: MemberValidation.nickname,
              decoration: memberInput(
                context,
                '닉네임',
                hint: '크루에게 보여줄 이름',
                error: vm.errorField == 'nickname' ? vm.error : null,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              errorBuilder: (context, error) => AppText(error),
              key: const Key('signup-email'),
              controller: _email,
              maxLength: InputLimits.email,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              onChanged: _identityChanged,
              keyboardType: TextInputType.emailAddress,
              validator: MemberValidation.email,
              decoration: memberInput(
                context,
                '이메일',
                error: vm.errorField == 'email' ? vm.error : null,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('signup-check'),
              onPressed: vm.busy ? null : _checkAvailability,
              icon: const Icon(Icons.fact_check_outlined),
              label: const AppText('이메일·닉네임 중복 확인'),
            ),
            if (_available) const AppText('현재 사용 가능한 이메일과 닉네임입니다.'),
            AppText(
              vm.sharedMode
                  ? '팀 공용 서버의 계정을 확인합니다. 최종 가입 시 다시 검사해요.'
                  : '이 기기에 저장된 계정만 확인합니다.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (vm.sharedMode) ...[
              EmailCodeField(
                email: _email,
                forSignup: true,
                onChanged: (proof) => setState(() => _emailProof = proof),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              errorBuilder: (context, error) => AppText(error),
              key: const Key('signup-password'),
              controller: _password,
              maxLength: InputLimits.password,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              obscureText: _obscure,
              validator: MemberValidation.password,
              decoration: memberInput(
                context,
                '비밀번호',
                hint: '영문·숫자 포함 8자 이상',
                suffix: IconButton(
                  tooltip: context.tr('비밀번호 표시 전환'),
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              errorBuilder: (context, error) => AppText(error),
              key: const Key('signup-confirm'),
              controller: _confirm,
              maxLength: InputLimits.password,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              obscureText: _obscure,
              validator: (v) => InputLimits.exceeds(v, InputLimits.password)
                  ? '비밀번호는 ${InputLimits.password}자 이내로 입력해주세요.'
                  : v == _password.text && v!.isNotEmpty
                  ? null
                  : '비밀번호가 일치하지 않아요.',
              decoration: memberInput(context, '비밀번호 확인'),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppText(
                  vm.sharedMode
                      ? '팀 공용 서버에 계정·설문·일정을 저장하며 운영자가 관리할 수 있어요. 설문 완료 후 닉네임·관심 종목·지역·시간대·운동 수준·자기소개는 회원 추천에 표시돼요. 입력한 이메일로 받은 인증번호를 확인한 뒤 계정을 만듭니다. 학습용 비밀번호를 사용해주세요.'
                      : '학습용 로컬 프로토타입입니다. 입력 정보는 이 기기에 저장되며 서버 계정 생성이나 이메일 인증은 진행하지 않아요. 실제 개인정보와 다른 곳에서 쓰는 비밀번호는 입력하지 마세요.',
                ),
              ),
            ),
            CheckboxListTile(
              key: const Key('signup-agreement'),
              contentPadding: EdgeInsets.zero,
              title: AppText(
                vm.sharedMode
                    ? '프로토타입 이용·공용 서버 저장 안내를 확인했어요'
                    : '프로토타입 이용·기기 저장 안내를 확인했어요',
              ),
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v!),
            ),
            if (_agreementError != null)
              AppText(
                _agreementError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (vm.errorField != 'nickname' && vm.errorField != 'email')
              MemberError(vm),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('signup-submit'),
              onPressed: vm.busy || (vm.sharedMode && _emailProof == null)
                  ? null
                  : submit,
              child: AppText(
                vm.busy
                    ? '계정 만드는 중…'
                    : vm.sharedMode
                    ? '인증하고 계정 만들기'
                    : '계정 만들기',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
