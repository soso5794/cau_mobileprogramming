import 'package:flutter/foundation.dart';

class RunningFailure implements Exception {
  const RunningFailure(this.message, {this.code = 'failed'});
  final String message, code;
}

@immutable
class RunningPoint {
  const RunningPoint(
    this.latitude,
    this.longitude,
    this.time, {
    this.segment = 0,
  });
  final double latitude, longitude;
  final DateTime time;
  final int segment;
  factory RunningPoint.fromJson(Map<String, dynamic> j) => RunningPoint(
    (j['lat'] as num).toDouble(),
    (j['lng'] as num).toDouble(),
    DateTime.fromMillisecondsSinceEpoch(j['time'] as int, isUtc: true),
    segment: j['segment'] as int? ?? 0,
  );
  Map<String, Object> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'time': time.millisecondsSinceEpoch,
    'segment': segment,
  };
}

@immutable
class RunningRecord {
  RunningRecord({
    required this.id,
    required this.origin,
    required this.title,
    required this.start,
    required this.end,
    required this.meters,
    required this.recordingMethod,
    this.isExample = false,
    this.activeMilliseconds,
    List<RunningPoint> route = const [],
  }) : route = List.unmodifiable(route);
  final String id, origin, title;
  final DateTime start, end;
  final double meters;
  final int recordingMethod;
  final bool isExample;
  final int? activeMilliseconds;
  bool get isMeasured => activeMilliseconds != null;
  final List<RunningPoint> route;
  Duration get elapsed => activeMilliseconds == null
      ? end.difference(start)
      : Duration(milliseconds: activeMilliseconds!);
  int get paceSeconds =>
      (elapsed.inMilliseconds / 1000 / (meters / 1000)).round();
  String get distanceLabel => '${(meters / 1000).toStringAsFixed(2)} km';
  String get durationLabel => formatRunningDuration(elapsed.inSeconds);
  String get paceLabel =>
      '${paceSeconds ~/ 60}:${(paceSeconds % 60).toString().padLeft(2, '0')} /km';
  String get dateLabel {
    final d = start.toLocal();
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  bool get validSummary =>
      id.isNotEmpty &&
      origin.isNotEmpty &&
      (recordingMethod == 1 || recordingMethod == 2) &&
      meters.isFinite &&
      meters > 0 &&
      end.isAfter(start) &&
      (activeMilliseconds == null ||
          (activeMilliseconds! > 0 &&
              activeMilliseconds! <= end.difference(start).inMilliseconds));
  bool get validRoute {
    if (!validSummary || route.length < 2) return false;
    for (var i = 0; i < route.length; i++) {
      final p = route[i];
      if (!p.latitude.isFinite ||
          !p.longitude.isFinite ||
          p.latitude.abs() > 90 ||
          p.longitude.abs() > 180 ||
          p.time.isBefore(start) ||
          p.time.isAfter(end) ||
          p.segment < 0 ||
          (i > 0 &&
              (!p.time.isAfter(route[i - 1].time) ||
                  p.segment < route[i - 1].segment))) {
        return false;
      }
    }
    return route.any(
      (p) =>
          p.latitude != route.first.latitude ||
          p.longitude != route.first.longitude,
    );
  }

  factory RunningRecord.fromJson(Map<String, dynamic> j) => RunningRecord(
    id: j['id'] as String,
    origin: j['origin'] as String,
    title: j['title'] as String? ?? '러닝',
    start: DateTime.fromMillisecondsSinceEpoch(j['start'] as int, isUtc: true),
    end: DateTime.fromMillisecondsSinceEpoch(j['end'] as int, isUtc: true),
    meters: (j['meters'] as num).toDouble(),
    recordingMethod: j['method'] as int,
    activeMilliseconds: j['activeMilliseconds'] as int?,
    route: (j['route'] as List? ?? [])
        .map((p) => RunningPoint.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList(),
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'origin': origin,
    'title': title,
    'start': start.millisecondsSinceEpoch,
    'end': end.millisecondsSinceEpoch,
    'meters': meters,
    'method': recordingMethod,
    'activeMilliseconds': activeMilliseconds,
    'route': route.map((p) => p.toJson()).toList(),
  };
}

String formatRunningDuration(int seconds) {
  final min = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
  final sec = (seconds % 60).toString().padLeft(2, '0');
  return '${seconds ~/ 3600}:$min:$sec';
}
