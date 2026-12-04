import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'run_location_source.dart';

/// Course over ground, updated only from fixes accepted by the session.
class RunDirection {
  RunFix? _anchor;
  double? degrees;

  void reset() {
    _anchor = null;
    degrees = null;
  }

  // Never derive a course across a pause, resume, or lost signal.
  void start(RunFix fix) {
    _anchor = fix;
    _native(fix);
  }

  bool _native(RunFix fix) {
    final heading = fix.heading;
    final speed = fix.speed;
    if (heading == null ||
        !heading.isFinite ||
        heading < 0 ||
        heading >= 360 ||
        speed == null ||
        !speed.isFinite ||
        speed < .7 ||
        speed > 12) {
      return false;
    }
    degrees = heading;
    return true;
  }

  void update(RunFix fix) {
    final previous = _anchor;
    if (previous != null && !fix.time.isAfter(previous.time)) return;
    if (_native(fix)) {
      _anchor = fix;
      return;
    }
    if (previous == null || fix.time.difference(previous.time).inSeconds > 15) {
      _anchor = fix;
      return;
    }
    // An explicit stationary report is more reliable than GPS drift.
    if (fix.speed != null &&
        fix.speed!.isFinite &&
        fix.speed! >= 0 &&
        fix.speed! < .7) {
      _anchor = fix;
      return;
    }
    final distance = Geolocator.distanceBetween(
      previous.latitude,
      previous.longitude,
      fix.latitude,
      fix.longitude,
    );
    if (distance < math.max(5, math.max(previous.accuracy, fix.accuracy))) {
      return;
    }
    degrees =
        (Geolocator.bearingBetween(
              previous.latitude,
              previous.longitude,
              fix.latitude,
              fix.longitude,
            ) +
            360) %
        360;
    _anchor = fix;
  }
}
