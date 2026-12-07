import 'facing_direction_native.dart'
    if (dart.library.js_interop) 'facing_direction_web.dart'
    as platform;

/// The direction of the top of the phone screen, independent of GPS movement.
abstract interface class FacingDirectionSource {
  Stream<double?> watch({
    bool requestPermission = false,
    double? latitude,
    double? longitude,
  });
}

class PlatformFacingDirectionSource implements FacingDirectionSource {
  const PlatformFacingDirectionSource();
  @override
  Stream<double?> watch({
    bool requestPermission = false,
    double? latitude,
    double? longitude,
  }) => platform.watchFacingDirection(
    requestPermission: requestPermission,
    latitude: latitude,
    longitude: longitude,
  );
}
