import 'dart:async';

import 'package:flutter/foundation.dart';

import '../map/location_service.dart';
import '../map/sport_place.dart';
import 'weather_forecast.dart';
import 'weather_service.dart';

typedef CalendarForecastLoader =
    Future<WeatherForecast> Function(
      WeatherPlace place, {
      required bool refresh,
    });

/// One regional forecast serves every visible date; selecting a day never fetches.
class CalendarWeatherController extends ChangeNotifier {
  CalendarWeatherController({
    required this.loadForecast,
    required this.locationService,
    DateTime Function()? now,
    this.sport = '런닝',
  }) : _now = now ?? koreaNow;

  final CalendarForecastLoader loadForecast;
  final LocationService locationService;
  final DateTime Function() _now;
  WeatherPlace? place;
  WeatherForecast? forecast;
  String? error;
  bool loading = false;
  bool locating = false;
  bool _usingCurrentLocation = false;
  bool _disposed = false;
  int _request = 0;
  Timer? _locationTimeout;
  Completer<GeoPoint>? _pendingLocation;
  String sport;
  int hour = 18;
  static const calendarHour = 18;

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  bool isPast(DateTime date) =>
      DateTime(date.year, date.month, date.day).isBefore(today);

  DateTime get oldestDay => DateTime(today.year, today.month, today.day - 92);

  bool isTooOld(DateTime date) =>
      DateTime(date.year, date.month, date.day).isBefore(oldestDay);

  bool _inRange(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return !isTooOld(day) &&
        day.isBefore(DateTime(today.year, today.month, today.day + 7));
  }

  WeatherSample? sample(DateTime date, {int? atHour}) {
    final data = forecast;
    final day = DateTime(date.year, date.month, date.day);
    if (data == null || !_inRange(day)) {
      return null;
    }
    return weatherSampleAtKst(data, day, hour: atHour ?? hour);
  }

  List<WeatherSample> hoursOn(DateTime date) {
    if (forecast == null || !_inRange(date)) {
      return const [];
    }
    return forecast!.hours.where((sample) {
      final kst = sample.time.toUtc().add(const Duration(hours: 9));
      return kst.year == date.year &&
          kst.month == date.month &&
          kst.day == date.day;
    }).toList();
  }

  void selectSport(String value) {
    if (!ExerciseConditions.sports.contains(value) || sport == value) return;
    sport = value;
    notifyListeners();
  }

  void selectHour(int value) {
    if (value < 0 || value > 23 || hour == value) return;
    hour = value;
    notifyListeners();
  }

  Future<void> selectPlace(WeatherPlace value) {
    final request = ++_request;
    _cancelLocationRequest();
    _usingCurrentLocation = false;
    return _fetch(value, request);
  }

  void _cancelLocationRequest() {
    _locationTimeout?.cancel();
    _locationTimeout = null;
    final pending = _pendingLocation;
    _pendingLocation = null;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const LocationFailure('위치 요청이 취소되었어요.'));
    }
  }

  Future<void> useCurrentLocation({bool refresh = false}) async {
    final request = ++_request;
    _cancelLocationRequest();
    _usingCurrentLocation = true;
    locating = true;
    loading = true;
    forecast = null;
    place = null;
    error = null;
    notifyListeners();
    final pending = Completer<GeoPoint>();
    _pendingLocation = pending;
    _locationTimeout = Timer(const Duration(seconds: 15), () {
      if (!pending.isCompleted) {
        pending.completeError(
          const LocationFailure('현재 위치 확인 시간이 초과되었어요. 다시 시도하거나 지역을 검색해주세요.'),
        );
      }
    });
    try {
      Future<GeoPoint>.sync(locationService.current).then<void>(
        (point) {
          if (!pending.isCompleted) pending.complete(point);
        },
        onError: (Object failure, StackTrace stack) {
          if (!pending.isCompleted) pending.completeError(failure, stack);
        },
      );
      final point = await pending.future;
      if (_disposed || request != _request) return;
      _cancelLocationRequest();
      await _fetch(
        WeatherPlace('현재 위치', point.latitude, point.longitude),
        request,
        refresh: refresh,
      );
    } catch (failure) {
      if (_disposed || request != _request) return;
      locating = false;
      loading = false;
      error = failure is LocationFailure
          ? failure.message
          : '현재 위치를 확인하지 못했어요. 다시 시도하거나 지역을 선택해주세요.';
      notifyListeners();
    } finally {
      if (identical(_pendingLocation, pending)) _cancelLocationRequest();
    }
  }

  Future<void> _fetch(
    WeatherPlace value,
    int request, {
    bool refresh = false,
  }) async {
    place = value;
    forecast = null;
    error = null;
    locating = false;
    loading = true;
    notifyListeners();
    try {
      final result = await loadForecast(value, refresh: refresh);
      if (_disposed || request != _request) return;
      forecast = result;
    } catch (failure) {
      if (_disposed || request != _request) return;
      error = failure is WeatherFailure
          ? failure.message
          : '날씨를 불러오지 못했어요. 연결을 확인하고 다시 시도해주세요.';
    }
    if (_disposed || request != _request) return;
    loading = false;
    notifyListeners();
  }

  Future<void> refresh() {
    if (_usingCurrentLocation) return useCurrentLocation(refresh: true);
    final value = place;
    if (value == null) return Future.value();
    return _fetch(value, ++_request, refresh: true);
  }

  void refreshIfStale() {
    final data = forecast;
    if (loading || data == null) return;
    final fetched = data.fetchedAt.toUtc().add(const Duration(hours: 9));
    if (_now().difference(fetched) >= const Duration(minutes: 15) ||
        fetched.year != today.year ||
        fetched.month != today.month ||
        fetched.day != today.day) {
      refresh();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _cancelLocationRequest();
    super.dispose();
  }
}
