import '../l10n/language_switch.dart';
import 'package:exercise_assist/l10n/app_localizations.dart';
import '../members/email_verification_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../members/member_models.dart';
import '../members/member_widgets.dart';
import '../routing/app_routes.dart';
import '../shared/input_limits.dart';
import '../design/linkup_brand.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  bool _obscure = true, _remember = true;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String target(String path) => Uri(
    path: path,
    queryParameters: AppRoutes.returnQuery(
      GoRouterState.of(context).uri.queryParameters['from'],
    ),
  ).toString();
  Future<void> submit() async {
    if (!_form.currentState!.validate()) return;
    await context.read<AppState>().members.login(
      _email.text,
      _password.text,
      _remember,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    return MemberPage(
      title: '',
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 12),
          child: LanguageSwitch(compact: true),
        ),
      ],
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 36, bottom: 32),
                child: Center(
                  child: LinkUpBrand(key: Key('linkup-login-brand')),
                ),
              ),
              AppText(
                vm.sharedMode
                    ? '팀 공용 서버 계정 · 같은 서버 주소에서 로그인하면 기기가 달라도 정보가 유지됩니다.'
                    : '로컬 프로토타입 · 실제 서비스 계정과 다른 이메일/비밀번호를 사용하세요.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                errorBuilder: (context, error) => AppText(error),
                key: const Key('login-email'),
                controller: _email,
                maxLength: InputLimits.email,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                validator: MemberValidation.email,
                decoration: memberInput(context, '이메일').copyWith(
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                errorBuilder: (context, error) => AppText(error),
                key: const Key('login-password'),
                controller: _password,
                maxLength: InputLimits.password,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => submit(),
                validator: (v) => (v ?? '').isEmpty
                    ? '비밀번호를 입력해주세요.'
                    : InputLimits.exceeds(v, InputLimits.password)
                    ? '비밀번호는 ${InputLimits.password}자 이내로 입력해주세요.'
                    : null,
                decoration: memberInput(
                  context,
                  '비밀번호',
                  error: vm.errorField == 'password' ? vm.error : null,
                  suffix: IconButton(
                    tooltip: context.tr(_obscure ? '비밀번호 표시' : '비밀번호 숨기기'),
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ).copyWith(counterText: ''),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const AppText('로그인 상태 유지'),
                value: _remember,
                onChanged: (v) => setState(() => _remember = v!),
              ),
              if (vm.errorField != 'password') MemberError(vm),
              FilledButton(
                key: const Key('login-submit'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.selectionLime,
                  foregroundColor: AppTheme.seed,
                  shape: const StadiumBorder(),
                ),
                onPressed: vm.busy ? null : submit,
                child: AppText(vm.busy ? '로그인 중…' : '로그인'),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: vm.busy
                        ? null
                        : () => context.push(target(AppRoutes.reset)),
                    child: const AppText('비밀번호 재설정'),
                  ),
                  TextButton(
                    onPressed: vm.busy
                        ? null
                        : () => context.push(target(AppRoutes.signup)),
                    child: const AppText('회원가입'),
                  ),
                ],
              ),
              if (vm.sharedMode) ...[
                TextButton.icon(
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const AppText('기존 기기 계정 공용 서버로 이전'),
                  onPressed: vm.busy
                      ? null
                      : () async {
                          if (!_form.currentState!.validate()) return;
                          final email = _email.text.trim();
                          final password = _password.text;
                          await showEmailVerificationDialog(
                            context,
                            email: email,
                            title: '이메일 인증 후 계정 이전',
                            description:
                                '기존 계정의 이메일 소유를 확인한 뒤 프로필·설문·일정을 복사합니다. 원본은 보존하고 기존 공용 계정은 덮어쓰지 않습니다.',
                            onSubmit: (proof) => vm.migrateLocalAccount(
                              email,
                              password,
                              emailProof: proof,
                            ),
                          );
                        },
                ),
                const AppText(
                  '이전은 기존 계정이 저장된 브라우저에서 한 번만 진행해주세요. DEMO는 기기 내 시연용으로 유지됩니다.',
                ),
              ],
              TextButton(
                key: const Key('open-operator-login'),
                onPressed: vm.busy
                    ? null
                    : () => context.push(AppRoutes.operatorLogin),
                child: AppText(
                  '운영자 로그인',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Divider(height: 32),
              OutlinedButton.icon(
                onPressed: vm.busy
                    ? null
                    : () => context.push(target(AppRoutes.demo)),
                icon: const Icon(Icons.science_outlined),
                label: const AppText('DEMO 계정으로 둘러보기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
