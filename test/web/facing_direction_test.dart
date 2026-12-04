@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:exercise_assist/running/facing_direction_web.dart';
import 'package:flutter_test/flutter_test.dart';

@JS('window')
external JSObject get _window;

@JS('DeviceOrientationEvent')
extension type _DeviceEvent._(JSObject _) implements JSObject {
  external factory _DeviceEvent(String type, JSObject init);
}

void main() {
  Future<void> flush() => Future<void>.delayed(Duration.zero);
  void dispatch(double alpha, {bool absolute = true, double? safari}) {
    final event = _DeviceEvent(
      'deviceorientation',
      {'alpha': alpha, 'absolute': absolute}.jsify()! as JSObject,
    );
    if (safari != null) {
      event.setProperty('webkitCompassHeading'.toJS, safari.toJS);
    }
    _window.callMethod<JSBoolean>('dispatchEvent'.toJS, event);
  }

  test(
    'absolute device orientation updates while stationary; relative yaw is ignored',
    () async {
      final values = <double?>[];
      final subscription = watchFacingDirection().listen(values.add);
      await flush();
      dispatch(270);
      await flush();
      expect(values.last, closeTo(90, .01));
      dispatch(180);
      await flush();
      expect(values.last, closeTo(180, .01));
      dispatch(0, absolute: false);
      await flush();
      expect(values.last, closeTo(180, .01));
      dispatch(0, absolute: false, safari: 45);
      await flush();
      expect(values.last, closeTo(45, .01));
      final count = values.length;
      await subscription.cancel();
      dispatch(90);
      await flush();
      expect(values.length, count);
    },
  );

  test(
    'permission is requested only on user action and denial is graceful',
    () async {
      final constructor = _window.getProperty<JSObject>(
        'DeviceOrientationEvent'.toJS,
      );
      final original = constructor.getProperty<JSAny?>(
        'requestPermission'.toJS,
      );
      var requests = 0;
      constructor.setProperty(
        'requestPermission'.toJS,
        (() {
          requests++;
          return Future<JSString>.value('denied'.toJS).toJS;
        }).toJS,
      );
      try {
        expect(await watchFacingDirection().first, isNull);
        expect(requests, 0);
        expect(
          await watchFacingDirection(requestPermission: true).first,
          isNull,
        );
        expect(requests, 1);
      } finally {
        constructor.setProperty('requestPermission'.toJS, original);
      }
    },
  );
}
