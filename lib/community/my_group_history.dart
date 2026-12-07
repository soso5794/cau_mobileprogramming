import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/workout_qr_session.dart';
import '../members/member_models.dart';
import '../models/app_state.dart';
import 'community_data.dart';

/// Read-only views: expiry never deletes XP, QR verification, or calendar data.
abstract final class MyGroupHistory {
  static bool recent(DateTime at, DateTime now) =>
      !at.isAfter(now) && at.isAfter(now.subtract(const Duration(days: 30)));

  static List<RecruitmentPreview> upcoming(
    Iterable<RecruitmentPreview> posts,
    String id,
    DateTime now, {
    required bool own,
  }) =>
      (posts
          .where(
            (p) =>
                !p.isDemo &&
                p.recruitmentInput != null &&
                p.recruitmentInput!.end.isAfter(now) &&
                (own
                    ? p.authorId == id
                    : p.authorId != id && p.attendees.contains(id)),
          )
          .toList()
        ..sort(
          (a, b) =>
              a.recruitmentInput!.start.compareTo(b.recruitmentInput!.start),
        ));

  static List<RecruitmentPreview> pastApplications(
    Iterable<RecruitmentPreview> posts,
    String id,
    DateTime now,
  ) =>
      (posts
          .where(
            (p) =>
                !p.isDemo &&
                p.attendees.contains(id) &&
                p.recruitmentInput != null &&
                recent(p.recruitmentInput!.end, now),
          )
          .toList()
        ..sort(
          (a, b) => b.recruitmentInput!.end.compareTo(a.recruitmentInput!.end),
        ));

  static List<WorkoutQrSession> verified(
    Iterable<WorkoutQrSession> sessions,
    MemberProfile me,
    DateTime now,
  ) =>
      (sessions
          .where(
            (s) =>
                me.verifiedSessionIds.contains(s.id) && recent(s.matchAt, now),
          )
          .toList()
        ..sort((a, b) => b.matchAt.compareTo(a.matchAt)));

  static Map<String, List<WorkoutQrSession>> mates(
    Iterable<WorkoutQrSession> verifiedSessions,
    String me,
  ) {
    final groups = <String, List<WorkoutQrSession>>{};
    for (final session in verifiedSessions) {
      // Only confirmed attendees, not all people who applied or were invited.
      for (final id in session.attendeeIds.toSet()) {
        if (id == me || id == WorkoutQrSession.accountFingerprint(me)) continue;
        (groups[id] ??= []).add(session);
      }
    }
    return groups;
  }
}

String _date(DateTime at) {
  final d = at.toLocal();
  return '${d.year}.${d.month}.${d.day}';
}

Map<String, String> _names(Iterable<MemberProfile> profiles) => {
  for (final p in profiles) ...{
    p.id: p.nickname,
    WorkoutQrSession.accountFingerprint(p.id): p.nickname,
  },
};

String _mateNames(
  WorkoutQrSession session,
  String me,
  Map<String, String> names,
) {
  final ids = session.attendeeIds.toSet()
    ..remove(me)
    ..remove(WorkoutQrSession.accountFingerprint(me));
  if (ids.isEmpty) return '확인된 메이트 없음';
  return ids.map((id) => names[id] ?? '이름 확인 불가').join(', ');
}

class MyWorkoutHistoryScreen extends StatelessWidget {
  const MyWorkoutHistoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final me = vm.profile;
    final now = DateTime.now();
    final sessions = me == null
        ? <WorkoutQrSession>[]
        : MyGroupHistory.verified(vm.operations.workoutSessions, me, now);
    final past = me == null
        ? <RecruitmentPreview>[]
        : MyGroupHistory.pastApplications(vm.operations.posts, me.id, now);
    final names = _names(vm.matchingProfiles);
    return Scaffold(
      appBar: AppBar(title: const AppText('이전 운동 내역')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const AppText('최근 30일 · 표시 기간이 지나도 XP와 인증 기록은 유지돼요.'),
          const SizedBox(height: 16),
          AppText('QR 인증 완료 운동', style: Theme.of(context).textTheme.titleLarge),
          if (sessions.isEmpty)
            const ListTile(title: AppText('최근 인증한 운동이 없어요.')),
          for (final s in sessions)
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: AppText('${s.sport} · ${s.teamName}'),
                subtitle: AppText(
                  '${_date(s.matchAt)} · ${s.place}\n${s.resultLabel}\n함께 인증한 메이트: ${_mateNames(s, me!.id, names)}',
                ),
              ),
            ),
          const SizedBox(height: 20),
          AppText('지난 모집 신청 내역', style: Theme.of(context).textTheme.titleLarge),
          const AppText('예정 시간이 끝난 모집이에요. 실제 운동 참여를 의미하지 않아요.'),
          if (past.isEmpty) const ListTile(title: AppText('지난 모집 신청 내역이 없어요.')),
          for (final p in past)
            Card(
              child: ListTile(
                title: Text(
                  p.isDemo || p.id.startsWith('sample-member-')
                      ? context.tr(p.title)
                      : p.title,
                ),
                subtitle: AppText(
                  '${p.time}\n${p.place} · ${p.authorId == me?.id ? '작성' : '참가 신청'}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Embedded in the existing mate recommendation page.
class RecentWorkoutMates extends StatelessWidget {
  const RecentWorkoutMates({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final me = vm.profile;
    if (me == null) return const SizedBox.shrink();
    final sessions = MyGroupHistory.verified(
      vm.operations.workoutSessions,
      me,
      DateTime.now(),
    );
    final groups = MyGroupHistory.mates(sessions, me.id);
    final names = _names(vm.matchingProfiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppText('최근 30일간 같은 QR 운동에 인증된 메이트만 표시해요.'),
        const SizedBox(height: 12),
        if (groups.isEmpty)
          const ListTile(title: AppText('함께 인증한 메이트가 아직 없어요.')),
        for (final entry in groups.entries)
          Card(
            child: ExpansionTile(
              leading: const Icon(Icons.person_outline),
              title: AppText(names[entry.key] ?? '이름 확인 불가 메이트'),
              subtitle: AppText('함께 인증 ${entry.value.length}회'),
              children: [
                for (final s in entry.value)
                  ListTile(
                    title: AppText('${s.sport} · ${s.teamName}'),
                    subtitle: AppText('${_date(s.matchAt)} · ${s.place}'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
