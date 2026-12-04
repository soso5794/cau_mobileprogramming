import 'dart:math' as math;

import '../weather/weather_forecast.dart';

part 'imported_places.dart';

/// 지도에 표시하는 운동 장소 한 곳.
///
/// 좌표는 공원·운동장의 "대략적인 위치"이며 코트 예약/점유 상태를 뜻하지 않는다.
/// 나중에 서버(모집글 DB)가 생기면 같은 모양의 데이터를 서버에서 받아오면 된다.
class SportPlace {
  const SportPlace({
    required this.id,
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.sports,
    required this.kind,
    this.note = '',
    this.address = '',
    this.hours = '',
    this.fee = '',
    this.booking = '',
    this.phone = '',
    this.homepage = '',
    this.photoUrl = '',
    this.source = '',
    this.updated = '',
  });

  final String id;
  final String name;
  final String area; // 자치구 등 짧은 지역명
  final double latitude, longitude;
  final List<String> sports; // '농구' / '런닝' / '축구'
  final String kind; // 실외 코트, 축구장, 러닝 코스 ...
  final String note;

  // ── 상세 정보 (모르는 값은 빈 문자열 → 화면에서 '정보 없음') ──
  final String address; // 도로명 주소
  final String hours; // 운영 시간
  final String fee; // 이용료
  final String booking; // 신청 방법 (인터넷 · 전화 · 방문)
  final String phone;
  final String homepage;
  final String photoUrl; // 공공데이터가 제공한 시설 사진 주소
  final String source; // '' = 앱에서 직접 고른 장소, 공공데이터, OpenStreetMap
  final String updated; // 데이터 기준일

  bool get isImported => source.isNotEmpty;
  bool get isIndoor => kind.contains('실내') || kind.contains('체육관');

  /// 상세 화면 표시용 출처 문구.
  String get sourceLabel => switch (source) {
    '' => '운동 Assist에서 고른 장소 (좌표는 대략적인 위치)',
    final s when updated.isNotEmpty => '$s · $updated 기준',
    final s => s,
  };

  bool supports(String sport) => sports.contains(sport);

  /// 기존 날씨 서비스(OpenMeteoWeatherService.fetch)를 그대로 재사용하기 위한 변환.
  WeatherPlace toWeatherPlace() => WeatherPlace(name, latitude, longitude);
}

/// 위도/경도 한 쌍. (패키지 LatLng에 의존하지 않아 순수 Dart 테스트가 가능하다.)
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude, longitude;
}

/// 두 지점 사이 직선 거리(km). 하버사인(Haversine) 공식.
double distanceKm(GeoPoint a, GeoPoint b) {
  const earthRadiusKm = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLng = rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) *
          math.cos(rad(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(h));
}

/// 화면용 거리 문자열: 1km 미만은 m, 그 이상은 소수 한 자리 km.
String formatDistance(double km) =>
    km < 1 ? '${(km * 1000).round()}m' : '${km.toStringAsFixed(1)}km';

/// 지도 탭에서 쓰는 장소 목록과 검색/정렬 규칙.
abstract final class SportPlaces {
  /// 기본 지도 중심: 중앙대 서울캠퍼스 주변 (기존 WeatherPlace와 같은 좌표).
  static const defaultCenter = GeoPoint(37.5053, 126.9571);

  /// 지도에서 다루는 종목. 날씨 지수(ExerciseConditions)가 지원하는 종목과 같다.
  static const mapSports = ExerciseConditions.sports;

  static const all = <SportPlace>[
    SportPlace(
      id: 'cau',
      name: '중앙대 서울캠퍼스 운동장',
      area: '동작구',
      latitude: 37.5053,
      longitude: 126.9571,
      sports: ['축구', '런닝'],
      kind: '학교 운동장',
      note: '학교 일정에 따라 개방 시간이 달라질 수 있어요.',
    ),
    SportPlace(
      id: 'boramae',
      name: '보라매공원',
      area: '동작구',
      latitude: 37.4925,
      longitude: 126.9200,
      sports: ['런닝', '축구', '농구'],
      kind: '공원 · 운동장',
      note: '트랙 러닝과 인조잔디 운동장이 함께 있어요.',
    ),
    SportPlace(
      id: 'nodeul',
      name: '노들섬',
      area: '용산구',
      latitude: 37.5175,
      longitude: 126.9580,
      sports: ['런닝'],
      kind: '러닝 코스',
      note: '한강대교를 건너는 짧은 순환 코스로 좋아요.',
    ),
    SportPlace(
      id: 'ichon',
      name: '이촌한강공원',
      area: '용산구',
      latitude: 37.5180,
      longitude: 126.9700,
      sports: ['런닝', '농구', '축구'],
      kind: '한강공원',
    ),
    SportPlace(
      id: 'yeouido',
      name: '여의도한강공원',
      area: '영등포구',
      latitude: 37.5283,
      longitude: 126.9326,
      sports: ['런닝', '농구'],
      kind: '한강공원',
      note: '러닝 크루가 많이 모이는 대표 코스예요.',
    ),
    SportPlace(
      id: 'banpo',
      name: '반포한강공원',
      area: '서초구',
      latitude: 37.5100,
      longitude: 126.9960,
      sports: ['런닝'],
      kind: '러닝 코스',
    ),
    SportPlace(
      id: 'hyochang',
      name: '효창운동장',
      area: '용산구',
      latitude: 37.5440,
      longitude: 126.9606,
      sports: ['축구'],
      kind: '축구장',
    ),
    SportPlace(
      id: 'namsan',
      name: '남산 둘레길',
      area: '중구',
      latitude: 37.5512,
      longitude: 126.9882,
      sports: ['런닝'],
      kind: '러닝 코스',
      note: '오르막이 있어 인터벌·언덕 훈련에 좋아요.',
    ),
    SportPlace(
      id: 'jangchung',
      name: '장충체육관 주변',
      area: '중구',
      latitude: 37.5583,
      longitude: 127.0068,
      sports: ['농구'],
      kind: '실내 체육관',
      note: '실내 시설이라 비 오는 날 대안으로 확인해보세요.',
    ),
    SportPlace(
      id: 'mangwon',
      name: '망원한강공원',
      area: '마포구',
      latitude: 37.5550,
      longitude: 126.8960,
      sports: ['런닝', '농구', '축구'],
      kind: '한강공원',
    ),
    SportPlace(
      id: 'worldcup',
      name: '서울월드컵경기장 주변',
      area: '마포구',
      latitude: 37.5683,
      longitude: 126.8973,
      sports: ['축구', '런닝'],
      kind: '축구장',
    ),
    SportPlace(
      id: 'seoulforest',
      name: '서울숲',
      area: '성동구',
      latitude: 37.5444,
      longitude: 127.0374,
      sports: ['런닝'],
      kind: '공원',
    ),
    SportPlace(
      id: 'ttukseom',
      name: '뚝섬한강공원',
      area: '광진구',
      latitude: 37.5296,
      longitude: 127.0670,
      sports: ['런닝', '농구'],
      kind: '한강공원',
    ),
    SportPlace(
      id: 'jamsil',
      name: '잠실종합운동장 주변',
      area: '송파구',
      latitude: 37.5157,
      longitude: 127.0728,
      sports: ['축구', '농구', '런닝'],
      kind: '종합운동장',
    ),
    SportPlace(
      id: 'olympic',
      name: '올림픽공원',
      area: '송파구',
      latitude: 37.5206,
      longitude: 127.1214,
      sports: ['런닝'],
      kind: '공원',
      note: '평지 순환로가 길어 장거리 러닝에 좋아요.',
    ),
  ];

  /// 사람들이 많이 뛰는 러닝 스팟 (좌표는 코스의 대표 지점, 대략적인 위치).
  static const runningSpots = <SportPlace>[
    SportPlace(
      id: 'run-seokchon',
      name: '석촌호수',
      area: '송파구',
      latitude: 37.5087,
      longitude: 127.1002,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '호수 한 바퀴 약 2.5km · 평탄하고 야간 조명이 밝아요.',
    ),
    SportPlace(
      id: 'run-dreamforest',
      name: '북서울꿈의숲',
      area: '강북구',
      latitude: 37.6206,
      longitude: 127.0405,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '숲길 순환 코스 · 완만한 언덕이 있어요.',
    ),
    SportPlace(
      id: 'run-yangjae',
      name: '양재천 산책로',
      area: '강남구',
      latitude: 37.4842,
      longitude: 127.0555,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '하천 따라 길게 이어지는 평지 코스.',
    ),
    SportPlace(
      id: 'run-anyang',
      name: '안양천 둔치',
      area: '양천구',
      latitude: 37.5315,
      longitude: 126.8815,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '자전거 도로와 분리된 보행로 · 장거리 러닝에 좋아요.',
    ),
    SportPlace(
      id: 'run-jungnang',
      name: '중랑천 둔치',
      area: '동대문구',
      latitude: 37.5790,
      longitude: 127.0560,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '한강까지 이어지는 하천 코스.',
    ),
    SportPlace(
      id: 'run-cheonggye',
      name: '청계천',
      area: '종로구',
      latitude: 37.5693,
      longitude: 126.9800,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '도심 하천 산책로 · 사람이 많은 시간은 피하세요.',
    ),
    SportPlace(
      id: 'run-gyeongui',
      name: '경의선숲길',
      area: '마포구',
      latitude: 37.5602,
      longitude: 126.9245,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '공원형 숲길 · 짧은 회복 러닝에 좋아요.',
    ),
    SportPlace(
      id: 'run-childrenpark',
      name: '서울어린이대공원',
      area: '광진구',
      latitude: 37.5480,
      longitude: 127.0746,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '공원 외곽 순환로.',
    ),
    SportPlace(
      id: 'run-seonyudo',
      name: '선유도공원',
      area: '영등포구',
      latitude: 37.5431,
      longitude: 126.8993,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '양화한강공원과 이어서 뛰기 좋아요.',
    ),
    SportPlace(
      id: 'run-gwangnaru',
      name: '광나루한강공원',
      area: '강동구',
      latitude: 37.5492,
      longitude: 127.1203,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '한강 동쪽 평지 코스.',
    ),
    SportPlace(
      id: 'run-nanji',
      name: '난지한강공원',
      area: '마포구',
      latitude: 37.5667,
      longitude: 126.8760,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '넓고 한적한 한강 코스.',
    ),
    SportPlace(
      id: 'run-bulgwang',
      name: '불광천',
      area: '은평구',
      latitude: 37.5905,
      longitude: 126.9128,
      sports: ['런닝'],
      kind: '러닝 스팟',
      note: '응암~증산 하천길 · 평탄해요.',
    ),
  ];

  /// 외부 데이터에서 가져온 농구장·축구장 (tool/place_data.py로 생성).
  /// 공공데이터포털 개방시설 + © OpenStreetMap contributors (ODbL).
  static const imported = _importedPlaces;

  /// 직접 고른 장소 + 러닝 스팟 + 외부 데이터 전체.
  static final List<SportPlace> everything = List.unmodifiable([
    ...all,
    ...runningSpots,
    ...imported,
  ]);

  /// 지도 '장소' 필터: [sports] 중 하나라도 되는 장소. 빈 집합이면 없음.
  static List<SportPlace> forLayers(Set<String> sports) => [
    for (final place in everything)
      if (place.sports.any(sports.contains)) place,
  ];

  static final Map<String, SportPlace> _byName = {
    for (final place in everything.reversed)
      place.name: place, // 같은 이름이면 직접 고른 장소 우선
  };

  static SportPlace? byName(String name) => _byName[name];

  /// [center]에서 가까운 순으로 [limit]곳. 지도 아래 카드 목록용.
  static List<SportPlace> nearest(
    GeoPoint center, {
    String? sport,
    int limit = 40,
  }) {
    final list = [
      for (final place in everything)
        if (sport == null || place.supports(sport)) place,
    ];
    double d(SportPlace p) =>
        distanceKm(center, GeoPoint(p.latitude, p.longitude));
    list.sort((a, b) => d(a).compareTo(d(b)));
    return List.unmodifiable(list.take(limit));
  }

  /// 종목별 전체 장소 수 (OSM 포함).
  static int countFor(String? sport) => sport == null
      ? everything.length
      : everything.where((p) => p.supports(sport)).length;

  /// [sport]가 null이면 전체, 아니면 해당 종목 장소만. (직접 고른 장소만 — OSM은 [nearest])
  /// [origin](내 위치)이 있으면 가까운 순으로 정렬한다.
  static List<SportPlace> visible({String? sport, GeoPoint? origin}) {
    final list = [
      for (final place in all)
        if (sport == null || place.supports(sport)) place,
    ];
    if (origin != null) {
      list.sort(
        (a, b) => distanceKm(
          origin,
          GeoPoint(a.latitude, a.longitude),
        ).compareTo(distanceKm(origin, GeoPoint(b.latitude, b.longitude))),
      );
    }
    return List.unmodifiable(list);
  }
}
