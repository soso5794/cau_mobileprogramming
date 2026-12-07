import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../ai/ai_settings_screen.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import 'member_widgets.dart';
import 'member_models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/language_switch.dart';

class MemberSettingsScreen extends StatelessWidget {
  const MemberSettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.members.profile;
    if (p == null) return const SizedBox.shrink();
    return MemberPage(
      title: '설정',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListTile(
            leading: Icon(Icons.translate),
            title: AppText('앱 언어'),
            subtitle: AppText('한국어 / English'),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 56, right: 16, bottom: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: LanguageSwitch(),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const AppText('알림 설정'),
            subtitle: const AppText('모집글 · 팀 소식 · 다가오는 일정'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.notifications),
          ),
          ListTile(
            key: const Key('settings-ai'),
            leading: const Icon(Icons.smart_toy_outlined),
            title: const AppText('AI settings'),
            subtitle: ListenableBuilder(
              listenable: app.aiSettings,
              builder: (context, _) => AppText(app.aiSettings.settings.summary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AiSettingsScreen()),
            ),
          ),
          const Divider(height: 32),
          Text(
            p.isDemo ? context.tr(p.nickname) : p.nickname,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(p.email),
          const SizedBox(height: 16),
          const AppText(
            '일반 계정은 공용 서버, DEMO는 이 기기에 저장됩니다. 실제 푸시 알림 발송은 아직 연결되지 않았어요.',
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: app.members.busy ? null : app.logout,
            icon: const Icon(Icons.logout),
            label: const AppText('로그아웃'),
          ),
          MemberError(app.members),
        ],
      ),
    );
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  late MemberProfile draft;
  bool _dirty = false, _allowExit = false, _confirming = false;
  @override
  void initState() {
    super.initState();
    draft = context.read<AppState>().members.profile!;
  }

  void change(MemberProfile p) => setState(() {
    draft = p;
    _dirty = true;
  });
  Future<void> exit() async {
    if (_confirming) return;
    _confirming = true;
    final discard = !_dirty || await confirmDiscard(context);
    if (!mounted) return;
    _confirming = false;
    if (discard) {
      setState(() => _allowExit = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.settings);
          }
        }
      });
    }
  }

  Future<void> pick(bool start) async {
    final m = start ? draft.quietStart : draft.quietEnd;
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      cancelText: context.tr('취소'),
      confirmText: context.tr('확인'),
    );
    if (!mounted || result == null) return;
    final value = result.hour * 60 + result.minute;
    if (value == (start ? draft.quietEnd : draft.quietStart)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: AppText('시작·종료 시간을 다르게 선택해주세요.')));
      return;
    }
    change(
      start
          ? draft.copyWith(quietStart: value)
          : draft.copyWith(quietEnd: value),
    );
  }

  String time(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  Future<void> save() async {
    final vm = context.read<AppState>().members;
    if (await vm.save(draft) && mounted) {
      setState(() => _dirty = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: AppText('알림 선호를 저장했어요.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final enabled = draft.notifications['enabled']!;
    return PopScope<Object?>(
      canPop: (!_dirty && !vm.busy) || _allowExit,
      onPopInvokedWithResult: (p, r) {
        if (!p && !vm.busy) exit();
      },
      child: MemberPage(
        title: '알림 설정',
        onBack: () {
          if (!vm.busy) exit();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppText(
              '모집 참가·병합 알림 설정은 새 앱 내 알림에 적용돼요. 나머지 알림과 기기 푸시는 아직 연결되지 않았어요.',
            ),
            SwitchListTile(
              key: const Key('notification-master'),
              title: const AppText('알림 받기'),
              value: enabled,
              onChanged: vm.busy
                  ? null
                  : (v) => change(
                      draft.copyWith(
                        notifications: {...draft.notifications, 'enabled': v},
                      ),
                    ),
            ),
            const Divider(),
            for (final entry in notificationLabels.entries)
              SwitchListTile(
                key: Key('notification-${entry.key}'),
                title: AppText(entry.value),
                value: draft.notifications[entry.key]!,
                onChanged: !enabled || vm.busy
                    ? null
                    : (v) => change(
                        draft.copyWith(
                          notifications: {...draft.notifications, entry.key: v},
                        ),
                      ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: draft.reminder,
              isExpanded: true,
              decoration: memberInput(context, '일정 알림 시점'),
              items: const [
                DropdownMenuItem(value: 1440, child: AppText('하루 전')),
                DropdownMenuItem(value: 60, child: AppText('1시간 전')),
                DropdownMenuItem(value: 30, child: AppText('30분 전')),
              ],
              onChanged:
                  !enabled || !draft.notifications['schedule']! || vm.busy
                  ? null
                  : (v) => change(draft.copyWith(reminder: v)),
            ),
            SwitchListTile(
              title: const AppText('방해금지 시간'),
              value: draft.quietEnabled,
              onChanged: !enabled || vm.busy
                  ? null
                  : (v) => change(draft.copyWith(quietEnabled: v)),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: enabled && draft.quietEnabled && !vm.busy
                      ? () => pick(true)
                      : null,
                  child: AppText('시작 ${time(draft.quietStart)}'),
                ),
                OutlinedButton(
                  onPressed: enabled && draft.quietEnabled && !vm.busy
                      ? () => pick(false)
                      : null,
                  child: AppText('종료 ${time(draft.quietEnd)}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const AppText(
              '종료가 시작보다 이르면 다음 날까지예요. 방해금지 시간은 향후 푸시 알림용이며 앱 내 목록에는 적용되지 않아요.',
            ),
            MemberError(vm),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('notifications-save'),
              onPressed: _dirty && !vm.busy ? save : null,
              child: AppText(vm.busy ? '저장 중…' : '설정 저장'),
            ),
          ],
        ),
      ),
    );
  }
}
