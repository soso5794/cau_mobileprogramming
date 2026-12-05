import 'package:exercise_assist/weather/weather_region_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundled regions support city, district, dong, aliases and spacing',
    () async {
      final search = WeatherRegionSearch();
      expect((await search.search('서울')).first.name, '서울특별시');
      expect((await search.search('서울특별시')).first.name, '서울특별시');
    expect((await search.search('서울시')).first.name, '서울특별시');
      expect((await search.search('동작구')).first.name, '서울특별시 동작구');
      for (final query in ['흑석동', '서울 동작구 흑석동', '서울특별시동작구흑석동']) {
        final result = (await search.search(query)).single;
        expect(result.name, '서울특별시 동작구 흑석동');
        expect(result.latitude, closeTo(37.5067, .001));
        expect(result.longitude, closeTo(126.9626, .001));
      }
      expect((await search.search('부산')).first.name, '부산광역시');
      expect((await search.search('경기 수원시')).first.name, '경기도 수원시');
      expect((await search.search('제주')).first.name, '제주특별자치도');
      expect(await search.search('없는지역이름'), isEmpty);
    expect(await search.search('이어도'), isEmpty);
      expect(await search.search('서울'), hasLength(20));
      await expectLater(search.search(' '), throwsFormatException);
      await expectLater(search.search('가' * 81), throwsFormatException);
    },
  );
}
