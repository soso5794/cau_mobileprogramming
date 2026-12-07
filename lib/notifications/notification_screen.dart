import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../group_merge/merge_screen.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import 'app_notice.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final center = context.watch<AppState>().notifications;
    return ListenableBuilder(
      listenable: center,
      builder: (context, _) {
        final count = center.unreadCount;
        return IconButton(
          key: const Key('notification-inbox'),
          tooltip: context.tr(count == 0 ? '알림' : '읽지 않은 알림 $count개'),
          onPressed: () => context.push(AppRoutes.notificationInbox),
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text(
              context.tr(count > 99 ? '99+' : '$count'),
              key: const Key('notification-unread-count'),
            ),
            child: const Icon(Icons.notifications_outlined),
          ),
        );
      },
    );
  }
}

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({super.key});

  @override
  State<NotificationInboxScreen> createState() =>
      _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  bool _onlyUnread = true;
  String? _owner;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _owner = app.notifications.accountKey;
    // Refresh the existing data source once when opening. No polling or push.
    if (app.members.sharedMode && app.members.profile?.isDemo != true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  Future<void> _refresh() async {
    final app = context.read<AppState>();
    if (_refreshing ||
        app.members.busy ||
        _owner != app.notifications.accountKey) {
      return;
    }
    setState(() => _refreshing = true);
    final ok = await app.members.refresh();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText(app.members.error ?? '알림 새로고침에 실패했어요.')),
      );
    }
  }

  void _open(AppNotice notice) {
    final app = context.read<AppState>();
    final owner = _owner;
    if (owner == null || owner != app.notifications.accountKey) return;
    app.notifications.markRead(notice.id, ownerKey: owner);
    final vm = app.members;
    if (notice.isMerge &&
        vm.operations.mergeRequests.any(
          (r) =>
              r.id == notice.targetId && r.requiredIds.contains(vm.profile?.id),
        )) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MergeRequestScreen(requestId: notice.targetId),
        ),
      );
    } else if (!notice.isMerge &&
        vm.operations.posts.any(
          (p) => p.id == notice.targetId && p.authorId == vm.profile?.id,
        )) {
      context.push('/community/posts/${Uri.encodeComponent(notice.targetId)}');
    } else {
      // The notice stays read, even when its underlying post/request was removed.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('종료되거나 삭제된 항목이에요. 알림은 읽음 처리했어요.')),
      );
    }
  }

  String _time(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}.${two(local.month)}.${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)} 확인';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final center = app.notifications;
    return ListenableBuilder(
      listenable: center,
      builder: (context, _) {
        final owner = _owner;
        if (owner == null || owner != center.accountKey) {
          return Scaffold(
            appBar: AppBar(title: const AppText('알림')),
            body: const Center(child: AppText('계정이 바뀌었어요. 알림을 다시 열어주세요.')),
          );
        }
        final items = center.items
            .where((n) => !_onlyUnread || !n.isRead)
            .toList();
        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const AppText('알림'),
            actions: [
              if (app.members.sharedMode && app.members.profile?.isDemo != true)
                IconButton(
                  tooltip: context.tr('알림 새로고침'),
                  onPressed: _refreshing || app.members.busy ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              if (MediaQuery.sizeOf(context).width < 360 ||
                  MediaQuery.textScalerOf(context).scale(14) > 20)
                IconButton(
                  key: const Key('notification-read-all'),
                  tooltip: context.tr('모두 읽음'),
                  onPressed: center.unreadCount == 0
                      ? null
                      : () => center.markAllRead(ownerKey: owner),
                  icon: const Icon(Icons.done_all),
                )
              else
                TextButton(
                  key: const Key('notification-read-all'),
                  onPressed: center.unreadCount == 0
                      ? null
                      : () => center.markAllRead(ownerKey: owner),
                  child: const AppText('모두 읽음'),
                ),
            ],
          ),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_refreshing) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ChoiceChip(
                        key: const Key('notification-filter-unread'),
                        label: AppText('안 읽음 (${center.unreadCount})'),
                        selected: _onlyUnread,
                        onSelected: (_) => setState(() => _onlyUnread = true),
                      ),
                      ChoiceChip(
                        key: const Key('notification-filter-all'),
                        label: const AppText('전체'),
                        selected: !_onlyUnread,
                        selectedColor: Theme.of(context).colorScheme.primary,
                        labelStyle: !_onlyUnread
                            ? TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary,
                              )
                            : null,
                        checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                        onSelected: (_) => setState(() => _onlyUnread = false),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  child: AppText(
                    app.members.sharedMode &&
                            app.members.profile?.isDemo != true
                        ? '새로고침 시 최신 모임 상태를 확인해요. 읽음 상태는 이 기기에 저장됩니다.'
                        : '이 기기의 실제 모집·병합 상태를 확인해요. 읽은 알림은 전체에서 다시 볼 수 있어요.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (center.storageError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppText(
                      center.storageError!,
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: AppText(
                            _onlyUnread ? '읽지 않은 알림이 없어요.' : '알림이 없어요.',
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final n = items[i];
                            return Card(
                              color: n.isRead
                                  ? null
                                  : scheme.secondaryContainer,
                              child: ListTile(
                                key: Key('notice-${n.id}'),
                                leading: Icon(
                                  n.isMerge
                                      ? Icons.groups_outlined
                                      : Icons.person_outline,
                                  color: n.isRead
                                      ? scheme.onSurfaceVariant
                                      : scheme.primary,
                                ),
                                title: AppText(
                                  n.title,
                                  style: TextStyle(
                                    fontWeight: n.isRead
                                        ? FontWeight.normal
                                        : FontWeight.w600,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppText(n.message),
                                    const SizedBox(height: 4),
                                    AppText(
                                      '${_time(n.observedAt)}${n.isRead ? ' · 읽음' : ' · 안 읽음'}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                                trailing: n.isRead
                                    ? null
                                    : Icon(
                                        Icons.circle,
                                        size: 9,
                                        color: scheme.error,
                                      ),
                                onTap: () => _open(n),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
