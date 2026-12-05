import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/recruitment/recruitment_location.dart';
import 'package:exercise_assist/routing/app_routes.dart';
import 'package:exercise_assist/weather/slot_weather.dart';
import 'package:exercise_assist/weather/weather_forecast.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

const _spot = RecruitmentLocation(
  name: '동네 공원 농구장',
  latitude: 37.501,
  longitude: 126.951,
  address: '서울 동작구',
);

WeatherSample _hour(DateTime local, {double rain = 0, double temp = 20}) =>
    WeatherSample(
      time: local.toUtc(),
      temperature: temp,
      humidity: 60,
      wind: 2,
      precipitation: rain > 50 ? 2 : 0,
      code: rain > 50 ? 61 : 1,
      rainProbability: rain,
    );

void main() {
  group('저장 장소 좌표', () {
    test('회원 정보 JSON에 좌표가 저장되고 다시 읽힌다', () {
      final p = MemberProfile.fromJson({
        'id': 'u1',
        'email': 'a@b.com',
        'nickname': '테스트',
        'savedPlaces': {
          _spot.name: _spot.toJson(),
          '이상한값': const {'name': ''},
        },
      });
      expect(p.savedPlaces.keys, [_spot.name]); // 잘못된 항목은 버림
      final again = MemberProfile.fromJson(p.toJson());
      expect(again.savedPlaces[_spot.name]!.latitude, _spot.latitude);
    });

    test('장소를 저장하면 지도에 나오고, 지우면 좌표도 사라진다', () async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final sport = app.selectedSports.first;

      await app.addLocation(sport, _spot.name, at: _spot);
      expect(app.savedPlace(_spot.name)?.address, '서울 동작구');
      expect(
        app.savedPlacesOnMap.map((e) => e.place.name),
        contains(_spot.name),
      );

      await app.removeLocation(sport, _spot.name);
      expect(app.savedPlace(_spot.name), isNull);
      expect(app.savedPlacesOnMap, isEmpty);
    });
  });

  group('지도 → 모집글 작성 주소', () {
    test('장소 좌표가 주소(query)로 오가며 그대로 복원된다', () {
      final uri = Uri.parse(AppRoutes.recruitmentCreate('농구', at: _spot));
      final back = AppRoutes.locationFromQuery(uri.queryParameters)!;
      expect(back.name, _spot.name);
      expect(back.latitude, closeTo(_spot.latitude, 1e-6));
      expect(back.address, _spot.address);
      expect(
        AppRoutes.locationFromQuery(const {'place': 'x', 'lat': 'abc'}),
        isNull,
      );
    });
  });

  group('모집 시간 날씨', () {
    final day = DateTime.now().add(const Duration(days: 1));
    DateTime at(int h) => DateTime(day.year, day.month, day.day, h);
    WeatherForecast forecast(List<WeatherSample> hours) => WeatherForecast(
      place: const WeatherPlace('테스트', 37.5, 126.9),
      current: hours.first,
      hours: hours,
      fetchedAt: DateTime.now(),
    );

    test('맑으면 대안 없이 점수만', () {
      final slot = slotWeather(
        forecast([_hour(at(19)), _hour(at(20))]),
        '농구',
        at(19),
      );
      expect(slot.outOfRange, isFalse);
      expect(slot.needsAlternative, isFalse);
      expect(slot.better, isNull);
    });

    test('비 예보면 같은 날 비 없는 시간을 추천', () {
      final slot = slotWeather(
        forecast([_hour(at(19), rain: 80), _hour(at(15)), _hour(at(23))]),
        '농구',
        at(19),
      );
      expect(slot.rainy, isTrue);
      expect(slot.better!.time, at(15).toUtc()); // 23시는 추천 범위(6~22시) 밖
    });

    test('예보 범위 밖이면 outOfRange', () {
      expect(
        slotWeather(forecast([_hour(at(10))]), '농구', at(19)).outOfRange,
        isTrue,
      );
    });
  });
}
