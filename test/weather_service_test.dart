import 'dart:async';
import 'dart:convert';

import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:exercise_assist/weather/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/weather_fixture.dart';

void main() {
  final place = WeatherPlace.choices.first;
  final now = DateTime.utc(2026, 11, 20, 3, 15);
  test(
    'HTTPS GET uses selected coordinates and explicit units; parses JSON',
    () async {
      final service = OpenMeteoWeatherService(
        clock: () => now,
        client: MockClient((r) async {
          expect(r.method, 'GET');
          expect(r.url.scheme, 'https');
          expect(r.url.host, 'api.open-meteo.com');
          expect(r.url.queryParameters['latitude'], '${place.latitude}');
          expect(r.url.queryParameters['longitude'], '${place.longitude}');
          expect(r.url.queryParameters['wind_speed_unit'], 'ms');
          expect(r.url.queryParameters['forecast_days'], '7');
          expect(r.url.queryParameters.containsKey('past_days'), isFalse);
          expect(r.url.queryParameters['timeformat'], 'unixtime');
          expect(r.headers.containsKey('authorization'), isFalse);
          return http.Response(
            jsonEncode(weatherFixture()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(service.close);
      final data = await service.fetch(place);
      expect(data.hours, hasLength(168));
      expect(data.current.temperature, 20);
      expect(data.hours[1].rainProbability, 80);
      expect(data.hours[1].precipitation, 2);
      expect(data.fetchedAt, now);
      expect(koreanWeatherTime(data.hours.first.time), '11/20 12:00');
      expect(koreanWeatherTime(data.hours.last.time), '11/27 11:00');
      final sameSample = weatherSampleAtKst(
        data,
        DateTime(2026, 11, 20),
        hour: 12,
      );
      expect(sameSample, data.hours.first);
      expect(
        exerciseScoreFromForecast('농구', data, DateTime(2026, 11, 20), hour: 12),
        94,
      );
      expect(
        weatherSampleAtKst(data, DateTime(2026, 11, 20), hour: 8),
        isNull,
        reason: '예보 범위 밖에는 임의 표본을 만들지 않아요.',
      );
    },
  );
  test(
    'calendar requests and parses all 99 days without expanding defaults',
    () async {
      final fixture = weatherFixture(pastDays: 92);
      final service = OpenMeteoWeatherService(
        pastDays: 92,
        client: MockClient((request) async {
          expect(request.url.queryParameters['past_days'], '92');
          expect(request.url.queryParameters['forecast_days'], '7');
          expect(request.url.queryParameters['timezone'], 'Asia/Seoul');
          return http.Response(
            jsonEncode(fixture),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(service.close);
      final result = await service.fetch(place);
      expect(result.hours, hasLength(2376));
      expect(
        result.hours.first.time,
        now.subtract(const Duration(days: 92, minutes: 15)),
      );
      expect(
        result.hours.last.time.difference(result.hours.first.time),
        const Duration(hours: 2375),
      );
      expect(
        () => WeatherForecast.fromJson(fixture, place: place, fetchedAt: now),
        throwsFormatException,
      );
      for (final invalid in [-1, 93]) {
        expect(
          () => OpenMeteoWeatherService(pastDays: invalid),
          throwsRangeError,
        );
        expect(
          () => WeatherForecast.fromJson(
            fixture,
            place: place,
            fetchedAt: now,
            pastDays: invalid,
          ),
          throwsRangeError,
        );
      }
    },
  );
  test('archived gaps omit only missing hours and keep strict validation', () {
    final fixture = weatherFixture(pastDays: 92);
    final hourly = fixture['hourly'] as Map<String, dynamic>;
    hourly['temperature_2m'] = List<Object?>.from(
      hourly['temperature_2m'] as List,
    );
    (hourly['temperature_2m'] as List)[6] = null; // First day, 18:00 KST.
    WeatherForecast parse() => WeatherForecast.fromJson(
      fixture,
      place: place,
      fetchedAt: now,
      pastDays: 92,
    );
    final result = parse();
    final oldest = now
        .add(const Duration(hours: 9))
        .subtract(const Duration(days: 92));
    expect(result.hours, hasLength(2375));
    expect(weatherSampleAtKst(result, oldest, hour: 18), isNull);
    expect(weatherSampleAtKst(result, oldest, hour: 17), isNotNull);
    expect(result.current.temperature, 20);
    (hourly['relative_humidity_2m'] as List)[6] = 101;
    expect(
      parse,
      throwsFormatException,
      reason: 'Present values in a partial row still need validation.',
    );
  });
  for (final defect in [
    'length',
    'order',
    'units',
    'range',
    'current',
    'too-long',
  ]) {
    test('extended calendar parser rejects $defect', () {
      final fixture = weatherFixture(pastDays: defect == 'too-long' ? 93 : 92);
      final hourly = fixture['hourly'] as Map<String, dynamic>;
      switch (defect) {
        case 'length':
          hourly['wind_speed_10m'] = [2];
        case 'order':
          (hourly['time'] as List)[100] = (hourly['time'] as List)[99];
        case 'units':
          (fixture['hourly_units'] as Map)['temperature_2m'] = '°F';
        case 'range':
          (hourly['precipitation_probability'] as List)[100] = -1;
        case 'current':
          fixture['current'] = <String, dynamic>{
            ...fixture['current'] as Map<String, dynamic>,
            'temperature_2m': null,
          };
      }
      expect(
        () => WeatherForecast.fromJson(
          fixture,
          place: place,
          fetchedAt: now,
          pastDays: 92,
        ),
        throwsFormatException,
      );
    });
  }
  for (final status in [429, 500]) {
    test('HTTP $status reports failure instead of demo data', () async {
      final service = OpenMeteoWeatherService(
        client: MockClient((_) async => http.Response('failed', status)),
      );
      addTearDown(service.close);
      await expectLater(service.fetch(place), throwsA(isA<WeatherFailure>()));
    });
  }
  test('network failure is actionable', () async {
    final service = OpenMeteoWeatherService(
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    addTearDown(service.close);
    await expectLater(
      service.fetch(place),
      throwsA(
        isA<WeatherFailure>().having(
          (e) => e.message,
          'message',
          contains('인터넷'),
        ),
      ),
    );
  });
  test('timeout does not leave loading forever', () async {
    final service = OpenMeteoWeatherService(
      timeout: const Duration(milliseconds: 5),
      client: MockClient((_) => Completer<http.Response>().future),
    );
    addTearDown(service.close);
    await expectLater(
      service.fetch(place),
      throwsA(
        isA<WeatherFailure>().having(
          (e) => e.message,
          'message',
          contains('시간이 초과'),
        ),
      ),
    );
  });
  for (final defect in [
    'json',
    'missing',
    'null',
    'length',
    'units',
    'order',
    'range',
  ]) {
    test('invalid $defect response is rejected', () async {
      final fixture = weatherFixture();
      final hourly = fixture['hourly'] as Map<String, dynamic>;
      switch (defect) {
        case 'missing':
          fixture.remove('current');
        case 'null':
          hourly['temperature_2m'] = [null, ...List.filled(167, 20)];
        case 'length':
          hourly['wind_speed_10m'] = [2.0];
        case 'units':
          (fixture['hourly_units'] as Map<String, dynamic>)['wind_speed_10m'] =
              'km/h';
        case 'order':
          (hourly['time'] as List<dynamic>)[1] =
              (hourly['time'] as List<dynamic>)[0];
        case 'range':
          (hourly['relative_humidity_2m'] as List<dynamic>)[0] = 105;
      }
      final service = OpenMeteoWeatherService(
        client: MockClient(
          (_) async => http.Response(
            defect == 'json' ? '<html>error</html>' : jsonEncode(fixture),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      addTearDown(service.close);
      await expectLater(service.fetch(place), throwsA(isA<WeatherFailure>()));
    });
  }
  test('sport-specific rain penalty, extreme cap and score bounds', () {
    WeatherSample sample({double rain = 0, double wind = 2, int code = 1}) =>
        WeatherSample(
          time: now,
          temperature: 20,
          humidity: 50,
          wind: wind,
          precipitation: rain,
          code: code,
          rainProbability: 0,
        );
    final basketball = ExerciseConditions.evaluate('농구', sample(rain: 2));
    final running = ExerciseConditions.evaluate('런닝', sample(rain: 2));
    expect(basketball.score, lessThan(running.score));
    expect(ExerciseConditions.evaluate('농구', sample()).score, 94);
    expect(
      ExerciseConditions.evaluate('농구', sample(code: 95)).score,
      lessThanOrEqualTo(20),
    );
    expect(
      ExerciseConditions.evaluate('축구', sample(code: 71)).score,
      lessThanOrEqualTo(20),
    );
    expect(
      ExerciseConditions.evaluate('런닝', sample(rain: 100, wind: 50)).score,
      0,
    );
    expect(
      () => ExerciseConditions.evaluate('unknown', sample()),
      throwsArgumentError,
    );
  });
}
