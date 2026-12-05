import '../members/member_models.dart';
import 'community_data.dart';

/// The search uses only known structured recruitment fields and public author
/// preferences. Missing data is never treated as a confirmed match.
class RecruitmentFilter {
  const RecruitmentFilter({this.sport, this.date, this.values = const {}});
  final String? sport;
  final DateTime? date;
  final Map<String, String> values;
  bool get active => sport != null || date != null || values.isNotEmpty;
}

class RecruitmentMatch {
  const RecruitmentMatch(this.post, this.score, this.reasons);
  final RecruitmentPreview post;
  final int score;
  final List<String> reasons;
}

class RecruitmentMatcher {
  static const sports = ['농구', '런닝', '축구'];
  static const times = ['평일 오전', '평일 오후', '평일 저녁', '주말 오전', '주말 오후', '주말 저녁'];
  static const durations = ['30분', '40분', '60분', '90분', '120분', '180분 이상'];
  static const purposes = ['친목·취미', '연습·성장', '경기·승부', '운동 습관', '팀·크루 가입'];
  static const skills = ['입문', '초급', '중급', '상급'];
  static const backgrounds = ['없음', '학교 운동부', '실업·프로', '응답 안 함'];
  static const frequencies = ['주 1회', '주 2회', '주 3회', '주 4회 이상', '불규칙'];
  static Set<String> tokens(String? s) => (s ?? '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  static String timeSlot(DateTime d) => '${d.weekday >= 6 ? '주말' : '평일'} ${d.hour < 12 ? '오전' : d.hour < 18 ? '오후' : '저녁'}';
  static bool containsText(String text, String? query) => query != null && query.trim().isNotEmpty && text.replaceAll(RegExp(r'\s+'), '').toLowerCase().contains(query.replaceAll(RegExp(r'\s+'), '').toLowerCase());
  static String position(String sport, String? raw) => switch (raw) {
    '포인트가드' || '슈팅가드' => '가드',
    '스몰포워드' || '파워포워드' => '포워드',
    '공격수' => 'FW', '미드필더' => 'MF', '수비수' => 'DF', '골키퍼' => 'GK',
    '미정' || '없음' || null => '', _ => raw ?? '',
  };
  static String? paceBand(String? raw) {
    if (raw == null) return null;
    final m = RegExp(r'^(\d{1,2}):([0-5]\d)$').firstMatch(raw.trim());
    if (m == null) return null;
    final sec = int.parse(m[1]!) * 60 + int.parse(m[2]!);
    if (sec <= 0) return null;
    return sec < 300 ? '5분/km 미만' : sec < 360 ? '5~6분/km' : sec < 420 ? '6~7분/km' : '7분/km 이상';
  }
  static String? distance(String? raw) => raw == '3km 이하' ? '3km' : raw == '풀' ? null : raw;
  static String? format(String sport, String? raw) => sport == '농구' && raw == '슈팅 연습' ? '자유 연습' : raw;
  static bool durationMatches(int minutes, String value) => value == '180분 이상' ? minutes >= 180 : minutes == int.tryParse(value.replaceAll('분', ''));
  static String locationText(RecruitmentPreview p) => '${p.place} ${p.recruitmentInput?.location?.address ?? ''}';
  static bool fieldMatches(RecruitmentPreview p, String key, String? value, {bool allowAny = false}) {
    if (value == null || value.isEmpty) return false;
    final options = tokens(p.recruitmentInput?.fields[key]);
    return options.contains(value) || (allowAny && options.contains('무관'));
  }

  static bool matches(RecruitmentPreview p, RecruitmentFilter filter, MemberProfile? author) {
    final input = p.recruitmentInput;
    final a = author?.answers[p.sport] ?? const <String,String>{};
    if (filter.sport != null && p.sport != filter.sport) return false;
    if (filter.date != null && (input == null || !sameDay(input.start, filter.date!))) return false;
    for (final e in filter.values.entries) {
      final v = e.value;
      final ok = switch (e.key) {
        '지역' => containsText(locationText(p), v),
        '장소' => containsText(p.place, v),
        '시간대' => input != null && timeSlot(input.start) == v,
        '운동 시간' => input != null && durationMatches(input.end.difference(input.start).inMinutes, v),
        '운동 강도' => input?.intensity == v,
        '작성자 운동 목적' => tokens(author?.common['purposes']).contains(v),
        '작성자 실력' => a['skill'] == v,
        '작성자 선수 경험' => a['playerBackground'] == v,
        '작성자 운동 횟수' => a['frequency'] == v,
        '작성자 주발' => a['foot'] == v,
        '작성자 선호 형태' => a['activityType'] == v || a['activityType'] == '둘 다',
        '모집 포지션' || '목표 페이스' => fieldMatches(p, e.key, v, allowAny: true),
        '경기 방식' || '목표 거리' || '운동 방식' => fieldMatches(p, e.key, v),
        _ => false,
      };
      if (!ok) return false;
    }
    return true;
  }

  static RecruitmentMatch evaluate(RecruitmentPreview p, MemberProfile? me, MemberProfile? author) {
    var score = 0;
    final reasons = <String>[];
    void add(bool ok, int points, String reason) { if (ok) { score += points; reasons.add(reason); } }
    if (me == null) return RecruitmentMatch(p, score, reasons);
    final input = p.recruitmentInput;
    final mine = me.answers[p.sport] ?? const <String,String>{};
    final theirs = author?.answers[p.sport] ?? const <String,String>{};
    add(me.sports.contains(p.sport), 30, '관심 종목');
    add(me.favorites.contains(p.sport), 10, '즐겨찾는 종목');
    add(containsText(locationText(p), me.common['region']), 15, '활동 지역 일치');
    add(containsText(p.place, me.common['place']) || (me.savedLocations[p.sport] ?? const <String>[]).any((s) => containsText(p.place, s)), 10, '선호 장소');
    if (input != null) {
      add(tokens(me.common['times']).contains(timeSlot(input.start)), 15, '선호 시간대');
      final duration = mine['duration'];
      add(duration != null && durationMatches(input.end.difference(input.start).inMinutes, duration), 5, '운동 시간 일치');
      if (p.sport == '런닝') {
        add(fieldMatches(p, '목표 거리', distance(mine['distance'])), 10, '선호 거리');
        add(fieldMatches(p, '목표 페이스', paceBand(mine['pace']), allowAny: true), 10, '페이스 호환');
      } else {
        final positions = [position(p.sport, mine['positions']), position(p.sport, mine['subPosition'])];
        add(positions.any((v) => fieldMatches(p, '모집 포지션', v, allowAny: true)), 10, '모집 포지션 호환');
        if (p.sport == '농구') add(fieldMatches(p, '경기 방식', format(p.sport, mine['activityType'])), 10, '선호 경기 방식');
      }
    }
    add(mine['skill']?.isNotEmpty == true && mine['skill'] == theirs['skill'], 5, '작성자 실력 유사');
    add(tokens(me.common['purposes']).intersection(tokens(author?.common['purposes'])).isNotEmpty, 5, '작성자 운동 목적 일치');
    add(mine['playerBackground']?.isNotEmpty == true && mine['playerBackground'] != '응답 안 함' && mine['playerBackground'] == theirs['playerBackground'], 3, '작성자 선수 경험 유사');
    add(mine['frequency']?.isNotEmpty == true && mine['frequency'] == theirs['frequency'], 3, '작성자 운동 빈도 일치');
    add(p.sport == '축구' && mine['activityType']?.isNotEmpty == true && (mine['activityType'] == theirs['activityType'] || theirs['activityType'] == '둘 다' || (mine['activityType'] == '둘 다' && theirs['activityType'] != null)), 5, '작성자 선호 형태 호환');
    return RecruitmentMatch(p, score, reasons);
  }

  static List<RecruitmentMatch> search({required Iterable<RecruitmentPreview> posts, required RecruitmentFilter filter, required MemberProfile? me, required Iterable<MemberProfile> profiles, required DateTime now}) {
    final authors = {for (final p in profiles) p.id: p, if (me != null) me.id: me};
    final result = <RecruitmentMatch>[];
    for (final p in posts) {
      if (!sports.contains(p.sport)) continue;
      final input = p.recruitmentInput;
      // Closed/full/past groups are kept out of discovery, but the owner's own
      // active groups remain manageable from the separate management action.
      if (p.merged || (input != null && (!input.start.isAfter(now) || p.attendees.length >= input.maxPeople))) continue;
      if (p.authorId != null && p.authorId == me?.id) continue;
      if (!filter.active && me != null && me.sports.isNotEmpty && !me.sports.contains(p.sport)) continue;
      final author = authors[p.authorId];
      if (!matches(p, filter, author)) continue;
      result.add(evaluate(p, me, author));
    }
    result.sort((a,b) {
      final score = b.score.compareTo(a.score);
      if (score != 0) return score;
      final x = a.post.recruitmentInput?.start, y = b.post.recruitmentInput?.start;
      if (x != null && y != null) { final t = x.compareTo(y); if (t != 0) return t; }
      if (x == null && y != null) return 1;
      if (x != null && y == null) return -1;
      return a.post.id.compareTo(b.post.id);
    });
    return result;
  }
}
