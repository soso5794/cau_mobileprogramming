import 'dart:convert';
import 'dart:math' as math;
import '../community/community_data.dart';
import '../recruitment/recruitment.dart';

/// All numeric and selected conditions are checked before any LLM request.
class MergeCandidate {
  const MergeCandidate(
    this.posts,
    this.input,
    this.members,
    this.score,
    this.distanceKm,
    this.overlapMinutes,
  );
  final List<RecruitmentPreview> posts;
  final RecruitmentInput input;
  final Set<String> members;
  final int score, overlapMinutes;
  final double distanceKm;
  // Shared fingerprints are stable across masked IDs and local time zones.
  // Keep the original JSON format for already saved local DEMO requests.
  String get fingerprint => posts.every((p) => p.mergeFingerprint != null)
      ? jsonEncode(posts.map((p) => p.mergeFingerprint!).toList())
      : jsonEncode(posts.map((p) => p.toJson()).toList());
  List<String> get extras =>
      posts.map((p) => p.recruitmentInput!.details.trim()).toList();
  String get originalTerms {
    final nonempty = extras.where((e) => e.isNotEmpty).toList();
    if (nonempty.length <= 1) return nonempty.join();
    return [
      for (var i = 0; i < posts.length; i++)
        if (extras[i].isNotEmpty) '모임 ${i + 1}: ${extras[i]}',
    ].join('\n');
  }
}

bool isShortGroup(RecruitmentPreview p, DateTime now) {
  final i = p.recruitmentInput;
  return !p.isDemo &&
      !p.merged &&
      p.authorId != null &&
      i != null &&
      i.allowMerge &&
      i.validate(now: now) == null &&
      p.attendees.length < i.minPeople &&
      i.location != null;
}

double _distance(RecruitmentInput a, RecruitmentInput b) {
  final x = a.location!, y = b.location!, rad = math.pi / 180;
  final h =
      math.pow(math.sin((x.latitude - y.latitude) * rad / 2), 2) +
      math.cos(x.latitude * rad) *
          math.cos(y.latitude * rad) *
          math.pow(math.sin((x.longitude - y.longitude) * rad / 2), 2);
  return 12742 * math.asin(math.sqrt(h.clamp(0.0, 1.0).toDouble()));
}

MergeCandidate? assessGroups(
  List<RecruitmentPreview> posts, {
  DateTime? now,
  bool requireMinimum = true,
}) {
  final at = now ?? DateTime.now();
  if (posts.length < 2 ||
      posts.length > 3 ||
      posts.map((p) => p.id).toSet().length != posts.length ||
      posts.map((p) => p.authorId).toSet().length != posts.length ||
      posts.any((p) => !isShortGroup(p, at))) {
    return null;
  }
  final inputs = posts.map((p) => p.recruitmentInput!).toList();
  final anchor = inputs.first;
  if (inputs.any((i) => i.sport != anchor.sport)) return null;
  final members = posts.expand((p) => p.attendees).toSet();
  final min = inputs.map((i) => i.minPeople).reduce(math.max);
  final max = inputs.map((i) => i.maxPeople).reduce(math.min);
  if (members.length > max ||
      min > max ||
      (requireMinimum && members.length < min)) {
    return null;
  }
  final start = inputs
      .map((i) => i.start)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final end = inputs.map((i) => i.end).reduce((a, b) => a.isBefore(b) ? a : b);
  final minutes = end.difference(start).inMinutes;
  if (minutes < 30) return null;
  double km = 0;
  for (var i = 0; i < inputs.length; i++) {
    for (var j = i + 1; j < inputs.length; j++) {
      km = math.max(km, _distance(inputs[i], inputs[j]));
    }
  }
  if (km > 3) return null;
  const intensities = ['가볍게', '보통', '강하게'];
  final levels = inputs.map((i) => intensities.indexOf(i.intensity)).toList();
  final gap = levels.reduce(math.max) - levels.reduce(math.min);
  if (gap > 1) return null;
  final fields = <String, String>{};
  for (final input in inputs) {
    for (final entry in input.fields.entries) {
      final old = fields[entry.key];
      if (entry.value == '무관') continue;
      if (old == null || old == '무관') {
        fields[entry.key] = entry.value;
        continue;
      }
      if (entry.key == '모집 포지션') {
        final roles = {...old.split(', '), ...entry.value.split(', ')}.toList()
          ..sort();
        fields[entry.key] = roles.join(
          ', ',
        ); // listed roles, not proof of actual role coverage
      } else if (old != entry.value) {
        return null;
      }
    }
  }
  final input = RecruitmentInput(
    sport: anchor.sport,
    start: start,
    end: end,
    place: anchor.place,
    minPeople: min,
    maxPeople: max,
    intensity: anchor.intensity,
    fields: fields,
    details: '',
    allowMerge: false,
    location: anchor.location,
  );
  if (input.validate(now: at) != null) return null;
  final longest = inputs
      .map((i) => i.end.difference(i.start).inMinutes)
      .reduce(math.max);
  final score =
      (45 * (1 - km / 3) + 40 * minutes / longest + 15 * (1 - gap / 2)).round();
  return MergeCandidate(
    List.unmodifiable(posts),
    input,
    Set.unmodifiable(members),
    score,
    km,
    minutes,
  );
}

bool hasConfirmedOverlap(
  MergeCandidate candidate,
  List<RecruitmentPreview> posts,
) => posts.any((p) {
  final i = p.recruitmentInput;
  return p.merged &&
      i != null &&
      i.start.isBefore(candidate.input.end) &&
      i.end.isAfter(candidate.input.start) &&
      p.attendees.any(candidate.members.contains);
});

List<MergeCandidate> recommendGroups(
  RecruitmentPreview source,
  List<RecruitmentPreview> all, {
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final pool = all
      .where(
        (p) =>
            assessGroups([source, p], now: at, requireMinimum: false) != null,
      )
      .toList();
  final result = <MergeCandidate>[];
  for (var i = 0; i < pool.length; i++) {
    final pair = assessGroups([source, pool[i]], now: at);
    if (pair != null && !hasConfirmedOverlap(pair, all)) result.add(pair);
    for (var j = i + 1; j < pool.length; j++) {
      final triple = assessGroups([source, pool[i], pool[j]], now: at);
      if (triple != null && !hasConfirmedOverlap(triple, all)) {
        result.add(triple);
      }
    }
  }
  result.sort((a, b) {
    final score = b.score.compareTo(a.score);
    if (score != 0) return score;
    final count = a.posts.length.compareTo(b.posts.length);
    return count != 0
        ? count
        : a.posts
              .map((p) => p.id)
              .join()
              .compareTo(b.posts.map((p) => p.id).join());
  });
  return result;
}

class MergeRequest {
  const MergeRequest({
    required this.id,
    required this.postIds,
    required this.fingerprint,
    required this.initiator,
    required this.requiredIds,
    required this.approvedIds,
    required this.terms,
    this.revision = 1,
    this.state = 'pending',
  });
  final String id, fingerprint, initiator, terms, state;
  final List<String> postIds, requiredIds, approvedIds;
  final int revision;
  MergeRequest update({
    List<String>? approvedIds,
    String? terms,
    int? revision,
    String? state,
  }) => MergeRequest(
    id: id,
    postIds: postIds,
    fingerprint: fingerprint,
    initiator: initiator,
    requiredIds: requiredIds,
    approvedIds: approvedIds ?? this.approvedIds,
    terms: terms ?? this.terms,
    revision: revision ?? this.revision,
    state: state ?? this.state,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'postIds': postIds,
    'fingerprint': fingerprint,
    'initiator': initiator,
    'requiredIds': requiredIds,
    'approvedIds': approvedIds,
    'terms': terms,
    'revision': revision,
    'state': state,
  };
  factory MergeRequest.fromJson(Map<String, dynamic> j) => MergeRequest(
    id: j['id'] as String,
    postIds: List<String>.from(j['postIds'] as List),
    fingerprint: j['fingerprint'] as String,
    initiator: j['initiator'] as String,
    requiredIds: List<String>.from(j['requiredIds'] as List),
    approvedIds: List<String>.from(j['approvedIds'] as List),
    terms: j['terms'] as String,
    revision: j['revision'] as int,
    state: j['state'] as String,
  );
  MergeCandidate? currentCandidate(
    List<RecruitmentPreview> posts, {
    DateTime? now,
  }) {
    final selected = <RecruitmentPreview>[];
    for (final id in postIds) {
      final p = posts.where((p) => p.id == id).firstOrNull;
      if (p == null) return null;
      selected.add(p);
    }
    final candidate = assessGroups(selected, now: now);
    return candidate != null &&
            candidate.fingerprint == fingerprint &&
            !hasConfirmedOverlap(candidate, posts)
        ? candidate
        : null;
  }
}
