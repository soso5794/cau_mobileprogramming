import 'package:exercise_assist/l10n/app_localizations.dart';
import '../shared/local_services.dart';
import '../shared/app_mode.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../members/member_widgets.dart';
import '../models/app_state.dart';
import '../shared/input_limits.dart';
import 'admin_gateway.dart';

class OperatorLoginScreen extends StatefulWidget {
  const OperatorLoginScreen({super.key});
  @override
  State<OperatorLoginScreen> createState() => _OperatorLoginScreenState();
}

class _OperatorLoginScreenState extends State<OperatorLoginScreen> {
  final _password = TextEditingController();
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    return MemberPage(
      title: '운영자 로그인',
      onBack: () => context.go('/login'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.admin_panel_settings_outlined, size: 56),
          const SizedBox(height: 20),
          const MemberHeading('운영자 전용', '회원정보·일정·랭킹·모집글을 관리합니다.'),
          const AppText('계정: $operatorEmail'),
          const SizedBox(height: 12),
          const AppText(
            'DEMO 계정과 별개입니다. 운영자 비밀번호로 로그인하며 연결된 서버의 운영 권한으로 회원과 운영 데이터를 관리합니다.',
          ),
          const SizedBox(height: 24),
          TextField(
            key: const Key('operator-password'),
            controller: _password,
            maxLength: InputLimits.password,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: memberInput(context, '운영자 비밀번호'),
            enabled: !vm.busy,
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('operator-login'),
            onPressed: vm.busy
                ? null
                : () async {
                    if (_password.text.isEmpty) return;
                    if (InputLimits.exceeds(_password.text, InputLimits.password)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: AppText('비밀번호는 ${InputLimits.password}자 이내로 입력해주세요.')),
                      );
                      return;
                    }
                    await vm.loginOperator(_password.text);
                  },
            child: AppText(vm.busy ? '인증 중…' : '운영자 로그인'),
          ),
          MemberError(vm),
          const SizedBox(height: 12),
          const AppText(
            useServer
                ? '로그인 정보는 프로젝트의 server/.operator-login.txt에서 확인할 수 있습니다. 운영자 로그인은 앱 재시작 시 다시 필요합니다.'
                // 로컬 시연 모드: 서버가 없으므로 시연용 비밀번호를 안내한다. (--dart-define=OPERATOR_PASSWORD로 변경 가능)
                : '로컬 시연 모드 운영자 비밀번호: ${LocalAdminGateway.defaultPassword}\n(빌드할 때 OPERATOR_PASSWORD로 바꿀 수 있어요.) 운영자 로그인은 앱 재시작 시 다시 필요합니다.',
          ),
        ],
      ),
    );
  }
}
