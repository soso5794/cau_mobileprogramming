import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../admin/operations_data.dart';
import '../members/member_models.dart';
import '../members/member_store.dart';
import 'app_notice.dart';

/// Client-side inbox. It observes existing member/operations snapshots instead
/// of adding server APIs. Read state/history are scoped to account and device.
class NotificationCenter extends ChangeNotifier {
  NotificationCenter({MemberStore? store, DateTime Function()? clock})
    : _store = store ?? MemoryMemberStore(),
      _clock = clock ?? DateTime.now;

  final MemberStore _store;
  final DateTime Function() _clock;
  final Map<String, _AccountInbox> _accounts = {};
  String? _accountKey;
  bool _disposed = false, _canWrite = true;
  String? storageError;
  Future<void> _writes = Future<void>.value();

  String? get accountKey => _accountKey;
  _AccountInbox? get _current => _accounts[_accountKey];
  List<AppNotice> get items =>
      List<AppNotice>.unmodifiable(_current?.items ?? const <AppNotice>[]);
  int get unreadCount => items.where((n) => !n.isRead).length;

  /// Called once before member initialization in production.
  Future<void> restore() async {
    try {
      final raw = await _store.read();
      if (raw != null) {
        final json = Map<String, dynamic>.from(
          jsonDecode(raw) as Map<dynamic, dynamic>,
        );
        final restored = json.map(
          (k, v) => MapEntry(
            k,
            _AccountInbox.fromJson(
              Map<String, dynamic>.from(v as Map<dynamic, dynamic>),
            ),
          ),
        );
        _accounts
          ..clear()
          ..addAll(restored);
      }
    } catch (_) {
      // Never overwrite an unreadable existing store with an empty inbox.
      _canWrite = false;
      storageError = '저장된 알림을 불러오지 못했어요. 이번 실행에서는 읽음 상태가 기기에 저장되지 않아요.';
    }
    if (!_disposed) notifyListeners();
  }

  /// Only call after a successful member snapshot/operation. No API calls here.
  void observe(
    MemberProfile? profile,
    OperationsData operations, {
    required bool sharedMode,
    required bool isOperator,
  }) {
    if (_disposed) return;
    final key = profile == null || isOperator
        ? null
        : '${profile.isDemo
              ? 'demo'
              : sharedMode
              ? 'shared'
              : 'local'}:${profile.id}';
    final changedAccount = key != _accountKey;
    _accountKey = key;
    if (key == null || profile == null) {
      if (changedAccount) notifyListeners();
      return;
    }
    final inbox = _accounts.putIfAbsent(key, _AccountInbox.new);
    var changed = false;
    final now = _clock();
    bool enabled(String category) =>
        profile.notifications['enabled'] != false &&
        profile.notifications[category] != false;

    void add({
      required String id,
      required String targetId,
      required String kind,
      required String title,
      required String message,
    }) {
      inbox.items.insert(
        0,
        AppNotice(
          id: id,
          targetId: targetId,
          kind: kind,
          title: title,
          message: message,
          observedAt: now,
        ),
      );
      // Keep a bounded history; deduplication keys remain separate.
      if (inbox.items.length > 200) inbox.items.removeLast();
      changed = true;
    }

    void mergeNotice(
      String event,
      String targetId,
      String kind,
      String title,
      String message,
    ) {
      if (!inbox.seenMerge.add(event)) return;
      changed = true; // also remember intentionally suppressed events
      if (enabled('merge')) {
        add(
          id: event,
          targetId: targetId,
          kind: kind,
          title: title,
          message: message,
        );
      }
    }

    final progress = <String, int>{};
    // Existing requests contain the latest revision/state, not a full event log.
    for (final r in operations.mergeRequests.reversed) {
      if (!r.requiredIds.contains(profile.id)) continue;
      final base = 'merge:${r.id}:${r.revision}';
      final approved = r.approvedIds.contains(profile.id);
      if (r.state == 'pending') {
        if (!approved) {
          mergeNotice(
            '$base:proposal',
            r.id,
            r.revision == 1 ? 'merge_request' : 'merge_change',
            r.revision == 1 ? '모임 병합 요청' : '병합 조건 변경',
            '${r.postIds.length}개 모임 · 제안 ${r.revision}차 조건을 확인해주세요.',
          );
        } else {
          // A proposal you submitted/accepted is not an incoming notification.
          if (inbox.seenMerge.add('$base:proposal')) changed = true;
          final count = r.approvedIds.length;
          progress[base] = count;
          final before = inbox.approvalCounts[base];
          if (before != null && count > before) {
            mergeNotice(
              '$base:approved:$count',
              r.id,
              'merge_approval',
              '병합 동의 현황 변경',
              '현재 $count/${r.requiredIds.length}명이 동의했어요.',
            );
          }
        }
      } else {
        final title = switch (r.state) {
          'completed' => '모임 병합 확정',
          'rejected' => '모임 병합 거절',
          'expired' => '모임 병합 요청 만료',
          _ => null,
        };
        if (title == null) continue;
        final message = switch (r.state) {
          'completed' => '모든 참가자가 동의했어요. 확정된 모임을 확인해주세요.',
          'rejected' => '병합 요청이 거절되었어요. 다른 모임을 찾아볼 수 있어요.',
          _ => '인원·조건 변경 또는 시간 경과로 요청이 종료되었어요.',
        };
        mergeNotice(
          '$base:${r.state}',
          r.id,
          'merge_${r.state}',
          title,
          message,
        );
      }
    }
    if (!mapEquals(inbox.approvalCounts, progress)) {
      inbox.approvalCounts = progress;
      changed = true;
    }

    // Mutual mate invitations and scheduling updates are derived from the
    // server/local operation snapshot. Notifications are account-scoped and
    // deduplicated by request state + update timestamp.
    for (final request in operations.mateRequests) {
      if (!request.involves(profile.id)) continue;
      String? kind;
      String? title;
      String? message;
      final incoming = request.recipientId == profile.id;
      switch (request.status) {
        case 'pending':
          if (incoming) {
            kind = 'mate_request';
            title = '운동 메이트 초대';
            message = '${request.senderNickname}님이 ${request.sport} 운동을 제안했어요.';
          }
          break;
        case 'accepted':
          if (!incoming) {
            kind = 'mate_accepted';
            title = '메이트 초대 수락';
            message = '${request.recipientNickname}님이 ${request.sport} 초대를 수락했어요. 일정을 정해보세요.';
          }
          break;
        case 'rejected':
          if (!incoming) {
            kind = 'mate_rejected';
            title = '메이트 초대 거절';
            message = '${request.recipientNickname}님이 ${request.sport} 초대를 거절했어요.';
          }
          break;
        case 'schedule_proposed':
          if (request.proposedBy != profile.id) {
            kind = 'mate_schedule';
            title = '운동 일정 제안';
            message = '${request.otherNickname(profile.id)}님이 시간과 장소를 제안했어요.';
          }
          break;
        case 'confirmed':
          if (request.proposedBy == profile.id) {
            kind = 'mate_confirmed';
            title = '운동 일정 확정';
            message = '${request.otherNickname(profile.id)}님이 일정을 확정했어요. 캘린더를 확인해주세요.';
          }
          break;
      }
      if (kind == null || title == null || message == null) continue;
      final event = '${request.id}:${request.status}:${request.updatedAt.toUtc().toIso8601String()}';
      if (!inbox.seenMate.add(event)) continue;
      changed = true;
      if (enabled('matching')) {
        add(
          id: 'mate:$event',
          targetId: request.id,
          kind: kind,
          title: title,
          message: message,
        );
      }
    }

    // Track joined posts to notice disappearance on a later valid snapshot.
    // A completed merge replaces its sources; that is not a cancellation.
    final joinedPosts = <String, String>{
      for (final p in operations.posts)
        if (!p.isDemo &&
            !p.merged &&
            p.recruitmentInput != null &&
            p.authorId != profile.id &&
            p.attendees.contains(profile.id))
          p.id: p.title,
    };
    for (final previous in inbox.joinedPosts.entries) {
      if (operations.posts.any((p) => p.id == previous.key) ||
          operations.mergeRequests.any(
            (r) => r.state == 'completed' && r.postIds.contains(previous.key),
          )) {
        continue;
      }
      if (enabled('recruitment')) {
        add(
          id: 'participation:${++inbox.sequence}',
          targetId: previous.key,
          kind: 'post_removed',
          title: '참가 모집 종료',
          message: '${previous.value} · 더 이상 확인할 수 없는 모집글이에요.',
        );
      }
    }
    if (!mapEquals(inbox.joinedPosts, joinedPosts)) {
      inbox.joinedPosts = joinedPosts;
      changed = true;
    }

    // Only the author's own real, non-merged recruitment posts. The first
    // snapshot is a baseline; it cannot tell when a historical join occurred.
    final posts = <String, Set<String>>{};
    for (final p in operations.posts) {
      if (p.isDemo ||
          p.merged ||
          p.authorId != profile.id ||
          p.recruitmentInput == null) {
        continue;
      }
      final members = p.attendees.toSet()..remove(profile.id);
      posts[p.id] = members;
      final before = inbox.participants[p.id];
      if (before == null || !enabled('recruitment')) continue;
      final joined = members.difference(before).length;
      final left = before.difference(members).length;
      if (joined > 0) {
        add(
          id: 'participation:${++inbox.sequence}',
          targetId: p.id,
          kind: 'join',
          title: '모집 참가',
          message: '${p.title} · $joined명이 새로 참가했어요.',
        );
      }
      if (left > 0) {
        add(
          id: 'participation:${++inbox.sequence}',
          targetId: p.id,
          kind: 'leave',
          title: '모집 참가 취소',
          message: '${p.title} · $left명이 참가를 취소했어요.',
        );
      }
    }
    if (posts.length != inbox.participants.length ||
        posts.entries.any(
          (e) => !setEquals(e.value, inbox.participants[e.key]),
        )) {
      inbox.participants = posts;
      changed = true;
    }
    if (changed) _save();
    if (changed || changedAccount) notifyListeners();
  }

  void deactivate() {
    if (_disposed || _accountKey == null) return;
    _accountKey = null;
    notifyListeners();
  }

  /// A stale screen from a previous login must never mark another inbox read.
  void markRead(String id, {required String ownerKey}) {
    final inbox = _current;
    if (ownerKey != _accountKey || inbox == null || _disposed) return;
    final i = inbox.items.indexWhere((n) => n.id == id && !n.isRead);
    if (i < 0) return;
    inbox.items[i] = inbox.items[i].read();
    _save();
    notifyListeners();
  }

  void markAllRead({required String ownerKey}) {
    final inbox = _current;
    if (ownerKey != _accountKey ||
        inbox == null ||
        _disposed ||
        unreadCount == 0) {
      return;
    }
    inbox.items = inbox.items.map((n) => n.isRead ? n : n.read()).toList();
    _save();
    notifyListeners();
  }

  void _save() {
    if (!_canWrite) return;
    final data = jsonEncode(_accounts.map((k, v) => MapEntry(k, v.toJson())));
    // Serialize writes so a slower earlier snapshot cannot undo a later read.
    _writes = _writes.then((_) async {
      try {
        await _store.write(data);
        if (storageError != null) {
          storageError = null;
          if (!_disposed) notifyListeners();
        }
      } catch (_) {
        storageError = '알림 저장에 실패했어요. 다시 실행하면 읽지 않은 알림으로 표시될 수 있어요.';
        if (!_disposed) notifyListeners();
      }
    });
    unawaited(_writes);
  }

  Future<void> flush() => _writes;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _AccountInbox {
  List<AppNotice> items = [];
  Set<String> seenMerge = {};
  Set<String> seenMate = {};
  Map<String, Set<String>> participants = {};
  Map<String, int> approvalCounts = {};
  Map<String, String> joinedPosts = {};
  int sequence = 0;

  _AccountInbox();
  _AccountInbox.fromJson(Map<String, dynamic> json)
    : items = (json['items'] as List<dynamic>)
          .map(
            (v) => AppNotice.fromJson(
              Map<String, dynamic>.from(v as Map<dynamic, dynamic>),
            ),
          )
          .toList(),
      seenMerge = Set<String>.from(json['seenMerge'] as List<dynamic>),
      seenMate = Set<String>.from(json['seenMate'] as List<dynamic>? ?? []),
      participants = Map<String, dynamic>.from(
        json['participants'] as Map<dynamic, dynamic>,
      ).map((k, v) => MapEntry(k, Set<String>.from(v as List<dynamic>))),
      approvalCounts = Map<String, int>.from(
        json['approvalCounts'] as Map<dynamic, dynamic>,
      ),
      joinedPosts = Map<String, String>.from(json['joinedPosts'] as Map? ?? {}),
      sequence = json['sequence'] as int;

  Map<String, Object> toJson() => {
    'items': items.map((n) => n.toJson()).toList(),
    'seenMerge': seenMerge.toList(),
    'seenMate': seenMate.toList(),
    'participants': participants.map((k, v) => MapEntry(k, v.toList())),
    'approvalCounts': approvalCounts,
    'joinedPosts': joinedPosts,
    'sequence': sequence,
  };
}
