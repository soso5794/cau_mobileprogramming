import '../community/community_data.dart';
import 'workout_event.dart';

/// Same membership-to-calendar rule as server/recruitment-calendar.mjs.
/// Used for local accounts; shared accounts receive canonical events from SQLite.
List<WorkoutEvent> recruitmentCalendar(
  String ownerId,
  List<WorkoutEvent> events,
  List<RecruitmentPreview> posts,
) {
  final old = {for (final e in events.where((e) => e.isRecruitment)) e.id: e};
  return [
    ...events.where((e) => !e.isRecruitment),
    for (final post in posts)
      if (!post.isDemo &&
          post.authorId != null &&
          post.recruitmentInput != null &&
          post.attendees.contains(ownerId))
        WorkoutEvent(
          id: 'recruitment-${post.id}',
          recruitmentId: post.id,
          title: post.title.length > 60
              ? post.title.substring(0, 60)
              : post.title,
          sport: post.recruitmentInput!.sport,
          start: post.recruitmentInput!.start,
          minutes:
              (post.recruitmentInput!.end
                          .difference(post.recruitmentInput!.start)
                          .inMilliseconds /
                      60000)
                  .ceil(),
          place: post.recruitmentInput!.place,
          notes: post.merged
              ? '병합 확정 모임 · 모집 상세에서 조건을 확인하세요.'
              : '참여 중인 모집 · 변경 및 참가 취소는 모집 상세에서 처리하세요.',
          completed: old['recruitment-${post.id}']?.completed ?? false,
        ),
  ];
}
