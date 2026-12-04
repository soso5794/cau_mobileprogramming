import 'dart:async';
import 'dart:math' as math;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window')
external _BrowserWindow get _window;

extension type _BrowserWindow(JSObject _) implements JSObject {
  @JS('DeviceOrientationEvent')
  external JSObject? get deviceOrientationEvent;
  external _Screen get screen;
  external double? get orientation;
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}
extension type _Screen(JSObject _) implements JSObject {
  external _ScreenOrientation? get orientation;
}
extension type _ScreenOrientation(JSObject _) implements JSObject {
  external double get angle;
}
extension type _OrientationEvent(JSObject _) implements JSObject {
  external double? get alpha;
  external double? get beta;
  external double? get gamma;
  external bool? get absolute;
  external double? get webkitCompassHeading;
  external double? get webkitCompassAccuracy;
}

bool _permissionGranted = false;

Stream<double?> watchFacingDirection({
  bool requestPermission = false,
  double? latitude,
  double? longitude,
}) {
  final constructor = _window.deviceOrientationEvent;
  if (constructor == null) return Stream.value(null);
  final request = constructor.getProperty<JSFunction?>(
    'requestPermission'.toJS,
  );
  if (request != null && !requestPermission && !_permissionGranted) {
    return Stream.value(null);
  }
  // Call synchronously from the compass button's gesture, before any awaits.
  final permission = request == null || _permissionGranted
      ? null
      : (request.callAsFunction(constructor, true.toJS) as JSPromise<JSString>)
            .toDart
            .then((value) => value.toDart, onError: (Object _) => 'denied');
  var listening = false, cancelled = false;
  late StreamController<double?> controller;
  final listener = ((_OrientationEvent event) {
    double? bearing;
    final angle = _window.screen.orientation?.angle ?? _window.orientation ?? 0;
    final safari = event.webkitCompassHeading;
    if (safari != null && safari.isFinite && safari >= 0 && safari < 360) {
      final accuracy = event.webkitCompassAccuracy;
      if (accuracy == null ||
          (accuracy.isFinite && accuracy >= 0 && accuracy <= 45)) {
        bearing = (safari + angle) % 360;
      }
    } else if (event.absolute == true &&
        event.alpha != null &&
        event.alpha!.isFinite) {
      final a = event.alpha! * math.pi / 180;
      final b = (event.beta ?? 0) * math.pi / 180;
      final g = (event.gamma ?? 0) * math.pi / 180;
      final screen = angle * math.pi / 180;
      // Project the screen's top edge onto the ground, also when tilted in landscape.
      final east =
          -math.sin(a) * math.cos(b) * math.cos(screen) +
          (math.cos(a) * math.cos(g) -
                  math.sin(a) * math.sin(b) * math.sin(g)) *
              math.sin(screen);
      final north =
          math.cos(a) * math.cos(b) * math.cos(screen) +
          (math.sin(a) * math.cos(g) +
                  math.cos(a) * math.sin(b) * math.sin(g)) *
              math.sin(screen);
      if (east.isFinite &&
          north.isFinite &&
          east * east + north * north > .01) {
        bearing = (math.atan2(east, north) * 180 / math.pi + 360) % 360;
      }
    } else {
      return;
    } // Relative-only yaw is not a compass direction.
    if (!cancelled) {
      controller.add(bearing);
    }
  }).toJS;
  controller = StreamController<double?>(
    onListen: () async {
      try {
        if (permission != null) {
          _permissionGranted = await permission == 'granted';
          if (!_permissionGranted) {
            if (!cancelled) controller.add(null);
            return;
          }
        }
        if (cancelled) return;
        _window.addEventListener('deviceorientationabsolute', listener);
        _window.addEventListener('deviceorientation', listener);
        listening = true;
      } catch (_) {
        if (!cancelled) controller.add(null);
      }
    },
    onCancel: () {
      cancelled = true;
      if (listening) {
        _window.removeEventListener('deviceorientationabsolute', listener);
        _window.removeEventListener('deviceorientation', listener);
      }
    },
  );
  return controller.stream;
}
