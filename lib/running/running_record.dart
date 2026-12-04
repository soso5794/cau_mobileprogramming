import 'package:flutter/foundation.dart';

class RunningFailure implements Exception {
  const RunningFailure(this.message, {this.code = 'failed'});
  final String message, code;
}

@immutable
class RunningPoint {
  const RunningPoint(this.latitude, this.longitude, this.time);
  final double latitude, longitude;
  final DateTime time;
  factory RunningPoint.fromJson(Map<String, dynamic> j) => RunningPoint(
    (j['lat'] as num).toDouble(),
    (j['lng'] as num).toDouble(),
    DateTime.fromMillisecondsSinceEpoch(j['time'] as int, isUtc: true),
  );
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
    List<RunningPoint> route = const [],
  }) : route = List.unmodifiable(route);
  final String id, origin, title;
  final DateTime start, end;
  final double meters;
  final int recordingMethod;
  final bool isExample;
  final List<RunningPoint> route;
  Duration get elapsed => end.difference(start);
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
      end.isAfter(start);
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
          (i > 0 && !p.time.isAfter(route[i - 1].time))) {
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
    route: (j['route'] as List? ?? [])
        .map((p) => RunningPoint.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList(),
  );
}

String formatRunningDuration(int seconds) {
  final min = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
  final sec = (seconds % 60).toString().padLeft(2, '0');
  return '${seconds ~/ 3600}:$min:$sec';
}
