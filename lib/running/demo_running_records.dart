import 'running_record.dart';

/// Fixed, synthetic routes for the DEMO account's list and detail previews.
/// These are never imported into Health Connect or the device's records DB.
List<RunningRecord> demoRunningRecords() => [
  _sample(
    'demo-running-river-5k',
    '한강 아침 러닝',
    DateTime(2026, 12, 2, 7, 30),
    5000,
    const Duration(minutes: 26, seconds: 30),
    const [
      (37.5116, 126.9967),
      (37.5130, 126.9874),
      (37.5160, 126.9780),
      (37.5184, 126.9700),
      (37.5160, 126.9780),
      (37.5130, 126.9874),
      (37.5116, 126.9967),
    ],
  ),
  _sample(
    'demo-running-park-3k',
    '공원 가벼운 러닝',
    DateTime(2026, 12, 1, 18, 10),
    3000,
    const Duration(minutes: 20, seconds: 15),
    const [
      (37.4928, 126.9185),
      (37.4943, 126.9168),
      (37.4971, 126.9170),
      (37.4981, 126.9200),
      (37.4964, 126.9227),
      (37.4935, 126.9221),
      (37.4928, 126.9185),
      (37.4943, 126.9168),
      (37.4971, 126.9170),
      (37.4981, 126.9200),
      (37.4964, 126.9227),
      (37.4935, 126.9221),
      (37.4928, 126.9185),
    ],
  ),
  _sample(
    'demo-running-weekend-10k',
    '주말 10km 러닝',
    DateTime(2026, 11, 29, 9),
    10000,
    const Duration(minutes: 55),
    const [
      (37.5285, 126.9320),
      (37.5320, 126.9250),
      (37.5355, 126.9170),
      (37.5390, 126.9080),
      (37.5420, 126.8980),
      (37.5390, 126.9080),
      (37.5355, 126.9170),
      (37.5320, 126.9250),
      (37.5285, 126.9320),
      (37.5320, 126.9250),
      (37.5355, 126.9170),
      (37.5390, 126.9080),
      (37.5420, 126.8980),
      (37.5390, 126.9080),
      (37.5355, 126.9170),
      (37.5320, 126.9250),
      (37.5285, 126.9320),
    ],
  ),
];

RunningRecord _sample(
  String id,
  String title,
  DateTime start,
  double meters,
  Duration elapsed,
  List<(double, double)> vertices,
) {
  final route = <RunningPoint>[];
  const samplesPerSegment = 8;
  final last = (vertices.length - 1) * samplesPerSegment;
  for (var i = 0; i <= last; i++) {
    final segment = i == last ? vertices.length - 2 : i ~/ samplesPerSegment;
    final fraction = i == last
        ? 1.0
        : (i % samplesPerSegment) / samplesPerSegment;
    final a = vertices[segment], b = vertices[segment + 1];
    route.add(
      RunningPoint(
        a.$1 + (b.$1 - a.$1) * fraction,
        a.$2 + (b.$2 - a.$2) * fraction,
        start.add(
          Duration(milliseconds: (elapsed.inMilliseconds * i / last).round()),
        ),
      ),
    );
  }
  return RunningRecord(
    id: id,
    origin: 'demo',
    title: title,
    start: start,
    end: start.add(elapsed),
    meters: meters,
    recordingMethod: 1,
    route: route,
    isExample: true,
  );
}
