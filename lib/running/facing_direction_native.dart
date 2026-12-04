import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Stream<double?> watchFacingDirection({
  bool requestPermission = false,
  double? latitude,
  double? longitude,
}) async* {
  if (defaultTargetPlatform != TargetPlatform.android) {
    yield null;
    return;
  }
  try {
    final available = await const MethodChannel(
      'exercise_assist/facing_direction_status',
    ).invokeMethod<bool>('available');
    if (available != true) {
      yield null;
      return;
    }
    yield* const EventChannel('exercise_assist/facing_direction')
        .receiveBroadcastStream({'latitude': latitude, 'longitude': longitude})
        .map(
          (event) => event is num && event.isFinite && event >= 0 && event < 360
              ? event.toDouble()
              : null,
        );
  } catch (_) {
    yield null;
  }
}
