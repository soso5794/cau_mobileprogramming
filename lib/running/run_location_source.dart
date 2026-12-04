import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'running_record.dart';

class RunFix {
  const RunFix(
    this.latitude,
    this.longitude,
    this.time,
    this.accuracy, {
    this.heading,
    this.speed,
  });
  final double latitude, longitude, accuracy;
  final double? heading, speed;
  final DateTime time;
}

abstract interface class RunLocationSource {
  Future<RunFix> prepare();
  Stream<RunFix> watch();
  Future<void> openSettings();
}

class GeolocatorRunLocationSource implements RunLocationSource {
  RunFix _fix(Position p) => RunFix(
    p.latitude,
    p.longitude,
    p.timestamp,
    p.accuracy,
    heading:
        p.hasHeading &&
            (!p.hasHeadingAccuracy ||
                (p.headingAccuracy.isFinite &&
                    p.headingAccuracy >= 0 &&
                    p.headingAccuracy <= 45))
        ? p.heading
        : null,
    speed: p.hasSpeed ? p.speed : null,
  );
  LocationSettings get _settings => const LocationSettings(
    accuracy: LocationAccuracy.best,
    distanceFilter: 0,
    timeLimit: Duration(seconds: 20),
  );
  @override
  Future<RunFix> prepare() async {
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
      throw const RunningFailure('직접 측정은 Android 앱과 웹에서 사용할 수 있어요.');
    }
    if (kIsWeb &&
        Uri.base.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(Uri.base.host)) {
      throw const RunningFailure(
        '위치 측정은 HTTPS 또는 localhost 주소에서 사용할 수 있어요. Android 앱도 이용할 수 있어요.',
      );
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const RunningFailure(
          '위치 서비스가 꺼져 있어요. 기기 설정에서 GPS를 켠 뒤 다시 시도해주세요.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const RunningFailure(
          '러닝 거리 측정에 위치 권한이 필요해요. 설정에서 정확한 위치를 허용한 뒤 다시 시도해주세요.',
        );
      }
      return _fix(
        await Geolocator.getCurrentPosition(locationSettings: _settings),
      );
    } on RunningFailure {
      rethrow;
    } on TimeoutException {
      throw const RunningFailure('GPS를 찾지 못했어요. 하늘이 보이는 곳으로 이동한 뒤 다시 시도해주세요.');
    } catch (_) {
      throw const RunningFailure(
        '위치를 읽지 못했어요. 위치 권한과 GPS 설정을 확인한 뒤 다시 시도해주세요.',
      );
    }
  }

  @override
  Stream<RunFix> watch() =>
      Geolocator.getPositionStream(locationSettings: _settings).map(_fix);
  @override
  Future<void> openSettings() async {
    if (kIsWeb) throw const RunningFailure('브라우저 주소창의 사이트 설정에서 위치 권한을 허용해주세요.');
    if (!await Geolocator.openAppSettings()) {
      throw const RunningFailure('설정을 열지 못했어요. 기기 설정에서 위치 권한을 확인해주세요.');
    }
  }
}
