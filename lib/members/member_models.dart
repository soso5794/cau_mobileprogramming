import '../recruitment/recruitment_location.dart';
import 'package:flutter/foundation.dart';
import '../calendar/workout_event.dart';
import '../shared/input_limits.dart';

const memberSports = ['농구', '런닝', '축구'];
const notificationLabels = <String, String>{
  'nearby': '내 근처 모집글',
  'recruitment': '내 모집글 참가·취소',
  'merge': '모임 병합 요청·상태 변경',
  'team': '팀·크루 소식',
  'schedule': '다가오는 일정',
  'application': '가입신청 결과',
  'changes': '일정·장소 변경',
};

@immutable
class MemberProfile {
  MemberProfile({
    required this.id,
    required this.email,
    required this.nickname,
    this.isDemo = false,
    this.onboarding = 'pending',
    Map<String, String> common = const {},
    List<String> sports = const [],
    Map<String, Map<String, String>> answers = const {},
    Set<String> favorites = const {},
    Map<String, bool> notifications = const {},
    this.reminder = 60,
    this.quietEnabled = false,
    this.quietStart = 1320,
    this.quietEnd = 480,
    List<WorkoutEvent> events = const [],
    Set<String> cancelledApplications = const {},
    Set<String> verifiedSessionIds = const {},
    this.tierExperiencePoints = 0,
    Map<String, List<String>> savedLocations = const {},
    Map<String, RecruitmentLocation> savedPlaces = const {},
  }) : savedPlaces = Map.unmodifiable(savedPlaces),
       savedLocations = Map.unmodifiable(
         savedLocations.map(
           (k, v) => MapEntry(k, List<String>.unmodifiable(v)),
         ),
       ),
       events = List.unmodifiable(events),
       common = Map.unmodifiable(common),
       sports = List.unmodifiable(sports),
       answers = Map.unmodifiable(
         answers.map(
           (k, v) => MapEntry(k, Map<String, String>.unmodifiable(v)),
         ),
       ),
       favorites = Set.unmodifiable(favorites),
       notifications = Map.unmodifiable({
         for (final k in notificationLabels.keys) k: true,
         'enabled': true,
         ...notifications,
       }),
       cancelledApplications = Set.unmodifiable(cancelledApplications),
       verifiedSessionIds = Set.unmodifiable(verifiedSessionIds);
  final Map<String, List<String>> savedLocations;

  /// 저장한 장소의 좌표·주소 (장소 이름 → 위치). 지도에서 ★로 다시 보여줄 때 쓴다.
  /// 이름만 저장된 예전 장소(savedLocations)는 그대로 두고, 좌표를 아는 장소만 여기에 추가된다.
  final Map<String, RecruitmentLocation> savedPlaces;
  final List<WorkoutEvent> events;
  final String id, email, nickname, onboarding;
  final bool isDemo, quietEnabled;
  final Map<String, String> common;
  final List<String> sports;
  final Map<String, Map<String, String>> answers;
  final Set<String> favorites, cancelledApplications, verifiedSessionIds;
  final Map<String, bool> notifications;
  final int reminder, quietStart, quietEnd, tierExperiencePoints;
  MemberProfile copyWith({
    String? nickname,
    String? onboarding,
    Map<String, String>? common,
    List<String>? sports,
    Map<String, Map<String, String>>? answers,
    Set<String>? favorites,
    Map<String, bool>? notifications,
    int? reminder,
    bool? quietEnabled,
    int? quietStart,
    int? quietEnd,
    List<WorkoutEvent>? events,
    Set<String>? cancelledApplications,
    Set<String>? verifiedSessionIds,
    int? tierExperiencePoints,
    Map<String, List<String>>? savedLocations,
    Map<String, RecruitmentLocation>? savedPlaces,
  }) => MemberProfile(
    events: events ?? this.events,
    savedLocations: savedLocations ?? this.savedLocations,
    savedPlaces: savedPlaces ?? this.savedPlaces,
    id: id,
    email: email,
    nickname: nickname ?? this.nickname,
    isDemo: isDemo,
    onboarding: onboarding ?? this.onboarding,
    common: common ?? this.common,
    sports: sports ?? this.sports,
    answers: answers ?? this.answers,
    favorites: favorites ?? this.favorites,
    notifications: notifications ?? this.notifications,
    reminder: reminder ?? this.reminder,
    quietEnabled: quietEnabled ?? this.quietEnabled,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    cancelledApplications: cancelledApplications ?? this.cancelledApplications,
    verifiedSessionIds: verifiedSessionIds ?? this.verifiedSessionIds,
    tierExperiencePoints: tierExperiencePoints ?? this.tierExperiencePoints,
  );
  Map<String, Object?> toJson() => {
    'savedLocations': savedLocations,
    // 비어 있으면 넣지 않아 예전 형식(서버 모드 포함)과 똑같이 저장된다
    if (savedPlaces.isNotEmpty)
      'savedPlaces': savedPlaces.map((k, v) => MapEntry(k, v.toJson())),
    'events': events.map((e) => e.toJson()).toList(),
    'id': id,
    'email': email,
    'nickname': nickname,
    'isDemo': isDemo,
    'onboarding': onboarding,
    'common': common,
    'sports': sports,
    'answers': answers,
    'favorites': favorites.toList(),
    'notifications': notifications,
    'reminder': reminder,
    'quietEnabled': quietEnabled,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'cancelledApplications': cancelledApplications.toList(),
    'verifiedSessionIds': verifiedSessionIds.toList(),
    'tierExperiencePoints': tierExperiencePoints,
  };
  factory MemberProfile.fromJson(Map<String, dynamic> j) => MemberProfile(
    savedLocations: (j['savedLocations'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, List<String>.from(v as List)),
    ),
    savedPlaces: _savedPlacesFromJson(j['savedPlaces']),
    events: (j['events'] as List? ?? [])
        .map((v) => WorkoutEvent.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList(),
    id: j['id'] as String,
    email: j['email'] as String,
    nickname: j['nickname'] as String,
    isDemo: j['isDemo'] as bool? ?? false,
    onboarding: j['onboarding'] as String? ?? 'pending',
    common: Map<String, String>.from(j['common'] as Map? ?? {}),
    sports: List<String>.from(j['sports'] as List? ?? []),
    answers: (j['answers'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, Map<String, String>.from(v as Map)),
    ),
    favorites: Set<String>.from(j['favorites'] as List? ?? []),
    notifications: Map<String, bool>.from(j['notifications'] as Map? ?? {}),
    reminder: j['reminder'] as int? ?? 60,
    quietEnabled: j['quietEnabled'] as bool? ?? false,
    quietStart: j['quietStart'] as int? ?? 1320,
    quietEnd: j['quietEnd'] as int? ?? 480,
    cancelledApplications: Set<String>.from(
      j['cancelledApplications'] as List? ?? [],
    ),
    verifiedSessionIds: Set<String>.from(
      j['verifiedSessionIds'] as List? ?? [],
    ),
    tierExperiencePoints: j['tierExperiencePoints'] as int? ?? 0,
  );
}

class MemberFailure implements Exception {
  const MemberFailure(this.message, {this.field});
  final String message;
  final String? field;
}

abstract final class MemberValidation {
  static String normalizeEmail(String s) => s.trim().toLowerCase();

  static String? email(String? v) {
    final value = (v ?? '').trim();
    if (InputLimits.exceeds(value, InputLimits.email)) {
      return '이메일은 ${InputLimits.email}자 이내로 입력해주세요.';
    }
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)
        ? null
        : '올바른 이메일 주소를 입력해주세요.';
  }

  static String? nickname(String? v) {
    final value = (v ?? '').trim();
    return InputLimits.lengthOf(value) < 2 ||
            InputLimits.exceeds(value, InputLimits.nickname)
        ? '닉네임은 2~${InputLimits.nickname}자로 입력해주세요.'
        : null;
  }

  static String? password(String? v) {
    if (InputLimits.exceeds(v, InputLimits.password)) {
      return '비밀번호는 ${InputLimits.password}자 이내로 입력해주세요.';
    }
    return (v?.length ?? 0) < 8 ||
            !RegExp(r'[A-Za-z]').hasMatch(v ?? '') ||
            !RegExp(r'[0-9]').hasMatch(v ?? '')
        ? '영문과 숫자를 포함해 8자 이상 입력해주세요.'
        : null;
  }

  /// 프로필 텍스트는 화면 제한과 별도로 저장 직전에 다시 검사합니다.
  static String? profileContent(MemberProfile profile) {
    for (final entry in profile.common.entries) {
      final max = switch (entry.key) {
        'bio' => InputLimits.profileBio,
        'region' => InputLimits.profileRegion,
        'place' => InputLimits.location,
        'age' || 'height' => 3,
        _ => InputLimits.sportAnswer,
      };
      if (InputLimits.exceeds(entry.value, max)) {
        final label = switch (entry.key) {
          'bio' => '자기소개',
          'region' => '활동 지역',
          'place' => '주 사용 장소',
          'age' => '나이',
          'height' => '키',
          _ => '프로필 항목',
        };
        return '$label 입력은 최대 $max자까지 가능해요.';
      }
    }
    for (final answers in profile.answers.values) {
      for (final entry in answers.entries) {
        final max = switch (entry.key) {
          'career' => InputLimits.career,
          'nationality' => InputLimits.nationality,
          'pace' => InputLimits.runningPace,
          _ => InputLimits.sportAnswer,
        };
        if (InputLimits.exceeds(entry.value, max)) {
          return '운동 프로필 입력은 최대 $max자까지 가능해요.';
        }
      }
    }
    return null;
  }
  static String? number(String? v, int min, int max, {bool required = false}) {
    if ((v ?? '').trim().isEmpty) return required ? '값을 입력해주세요.' : null;
    final n = int.tryParse(v!.trim());
    return n == null || n < min || n > max ? '$min~$max 사이의 숫자를 입력해주세요.' : null;
  }
}

/// 저장 장소 좌표 읽기. 값 하나가 망가져도 회원 정보 전체가 안 읽히는 일이 없도록
/// 잘못된 항목(타입 오류·좌표 범위 밖)은 조용히 버린다.
Map<String, RecruitmentLocation> _savedPlacesFromJson(Object? raw) {
  final out = <String, RecruitmentLocation>{};
  if (raw is! Map) return out;
  for (final e in raw.entries) {
    try {
      final at = RecruitmentLocation.fromJson(
        Map<String, dynamic>.from(e.value as Map),
      );
      if (e.key is String && at.isValid) out[e.key as String] = at;
    } catch (_) {
      // 버림
    }
  }
  return out;
}
