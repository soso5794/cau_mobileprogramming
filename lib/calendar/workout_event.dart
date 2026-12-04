import 'package:flutter/foundation.dart';

/// Personal or recruitment-linked event, serialized as UTC and displayed locally.
@immutable
class WorkoutEvent {
  const WorkoutEvent({
    required this.id,
    required this.title,
    required this.sport,
    required this.start,
    required this.minutes,
    this.place = '',
    this.notes = '',
    this.completed = false,
    this.recruitmentId,
  });
  final String id, title, sport, place, notes;
  final DateTime start;
  final int minutes;
  final bool completed;
  final String? recruitmentId;
  bool get isRecruitment =>
      recruitmentId != null || id.startsWith('recruitment-');
  DateTime get end => start.add(Duration(minutes: minutes));
  bool occursOn(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return start.isBefore(DateTime(date.year, date.month, date.day + 1)) &&
        end.isAfter(day);
  }

  bool overlaps(WorkoutEvent other) =>
      id != other.id && start.isBefore(other.end) && end.isAfter(other.start);
  WorkoutEvent withCompleted(bool value) => WorkoutEvent(
    id: id,
    title: title,
    sport: sport,
    start: start,
    minutes: minutes,
    place: place,
    notes: notes,
    completed: value,
    recruitmentId: recruitmentId,
  );
  Map<String, Object> toJson() => {
    'id': id,
    if (recruitmentId != null) 'recruitmentId': recruitmentId!,
    'title': title,
    'sport': sport,
    'start': start.toUtc().toIso8601String(),
    'minutes': minutes,
    'place': place,
    'notes': notes,
    'completed': completed,
  };
  factory WorkoutEvent.fromJson(Map<String, dynamic> j) => WorkoutEvent(
    id: j['id'] as String,
    recruitmentId: j['recruitmentId'] as String?,
    title: j['title'] as String,
    sport: j['sport'] as String,
    start: DateTime.parse(j['start'] as String).toLocal(),
    minutes: j['minutes'] as int,
    place: j['place'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    completed: j['completed'] as bool? ?? false,
  );
  String? validate() {
    if (title.trim().isEmpty || title.length > 60) {
      return '일정 제목은 1~60자로 입력해주세요.';
    }
    if (sport.trim().isEmpty) return '운동 종목을 선택해주세요.';
    if (minutes < (isRecruitment ? 1 : 10) ||
        minutes > (isRecruitment ? 1440 : 720)) {
      return isRecruitment
          ? '모집 일정은 1~1440분이어야 해요.'
          : '운동 시간은 10~720분으로 입력해주세요.';
    }
    if (place.length > (isRecruitment ? 120 : 100) || notes.length > 500) {
      return '장소는 ${isRecruitment ? 120 : 100}자, 메모는 500자 이내로 입력해주세요.';
    }
    if (start.year < 2000 || start.year > 2100) {
      return '2000~2100년 사이의 날짜를 선택해주세요.';
    }
    return null;
  }
}
