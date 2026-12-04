import 'package:exercise_assist/running/run_direction.dart';
import 'package:exercise_assist/running/run_location_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = DateTime.utc(2026, 12, 4);
  RunFix fix(
    int seconds,
    double lat,
    double lng, {
    double? heading,
    double? speed,
  }) => RunFix(
    lat,
    lng,
    base.add(Duration(seconds: seconds)),
    4,
    heading: heading,
    speed: speed,
  );

  test('uses movement bearing when the platform has no heading', () {
    final direction = RunDirection()..start(fix(0, 37.5, 127));
    expect(direction.degrees, isNull);
    direction.update(fix(5, 37.5, 127.0001));
    expect(direction.degrees, closeTo(90, .01));
    direction.update(fix(10, 37.5001, 127.0001));
    expect(direction.degrees, closeTo(0, .01));
    direction.update(fix(11, 37.500101, 127.0001));
    expect(direction.degrees, closeTo(0, .01));
  });

  test(
    'stationary, invalid headings and signal gaps retain last direction',
    () {
      final direction = RunDirection()
        ..start(fix(0, 37.5, 127, heading: 90, speed: 2));
      expect(direction.degrees, 90);
      direction.update(fix(1, 37.5001, 127, heading: 180, speed: 0));
      expect(direction.degrees, 90);
      direction.update(fix(2, 37.5001, 127, heading: double.nan, speed: 2));
      direction.update(fix(3, 37.5001, 127, heading: -1, speed: 2));
      expect(direction.degrees, 90);
      direction.update(fix(30, 37.51, 127));
      expect(direction.degrees, 90);
      direction.start(fix(40, 37.6, 127));
      expect(direction.degrees, 90);
      direction.update(fix(45, 37.6001, 127));
      expect(direction.degrees, closeTo(0, .01));
      direction.reset();
      expect(direction.degrees, isNull);
    },
  );
}
