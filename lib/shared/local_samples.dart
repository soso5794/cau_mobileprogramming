import '../community/community_data.dart';
import '../map/sport_place.dart';
import '../recruitment/recruitment.dart';
import '../recruitment/recruitment_location.dart';

/// 로컬 시연용 "예시 회원" 모집글.
///
/// 공용 서버를 쓰지 않으면 다른 사람이 쓴 모집글이 없어서 참가·병합·지도 핀을 시연할 수 없다.
/// 그래서 앱에 들어 있는 DEMO 회원들이 쓴 것처럼 실제 형식의 모집글을 만든다.
/// - 날짜는 오늘 기준 며칠 뒤로 계산해서 항상 "앞으로 열릴 모집"이 된다.
/// - 장소는 지도 운동 장소의 좌표를 써서 지도에 모집 핀으로 뜬다.
/// - 화면에는 "예시 회원" 출처로 표시해서 실제 사람의 글과 구분한다.
List<RecruitmentPreview> localSamplePosts(DateTime now) {
  RecruitmentPreview make({
    required String key,
    required String sport,
    required String placeName,
    required String author,
    required int dayOffset,
    required int hour,
    required int hours,
    required int min,
    required int max,
    required String intensity,
    required Map<String, String> fields,
    required String title,
    required String body,
    required String equipment,
    List<String> participants = const [],
    List<String> extras = const [],
  }) {
    final place = SportPlaces.byName(placeName)!;
    final day = DateTime(now.year, now.month, now.day).add(Duration(days: dayOffset));
    final start = DateTime(day.year, day.month, day.day, hour);
    final input = RecruitmentInput(
      sport: sport,
      start: start,
      end: start.add(Duration(hours: hours)),
      place: place.name,
      minPeople: min,
      maxPeople: max,
      intensity: intensity,
      fields: fields,
      details: '',
      allowMerge: true,
      location: RecruitmentLocation(
        name: place.name,
        address: '서울 ${place.area}',
        latitude: place.latitude,
        longitude: place.longitude,
      ),
    );
    return RecruitmentPreview(
      id: '$localSamplePrefix$key',
      sport: sport,
      title: title,
      time: input.schedule,
      place: place.name,
      condition: [intensity, ...fields.entries.map((e) => '${e.key}: ${e.value}')].join(' · '),
      people: '모집 $min~$max명',
      description: body,
      equipment: equipment,
      isDemo: false, // 참가·병합이 실제로 동작하도록 회원 글 형식
      authorId: author,
      recruitmentInput: input,
      extraConditions: extras,
      participantIds: participants,
    );
  }

  return [
    make(
      key: 'boramae-3v3',
      sport: '농구',
      placeName: '보라매공원',
      author: 'demo-basketball-gwanak',
      dayOffset: 1,
      hour: 19,
      hours: 2,
      min: 4,
      max: 6,
      intensity: '보통',
      fields: const {'경기 방식': '3대3', '모집 포지션': '무관'},
      title: '퇴근 후 보라매 3대3 하실 분',
      body: '저녁에 보라매공원 코트에서 3대3 해요. 실력 상관없이 즐겁게 하실 분 환영합니다.',
      equipment: '농구화 · 물',
      participants: const ['demo-basketball-yongsan', 'demo-basketball-seongnam'],
      extras: const ['공은 각자 하나씩 가져와요'],
    ),
    make(
      key: 'ichon-shooting',
      sport: '농구',
      placeName: '이촌한강공원',
      author: 'demo-basketball-yongsan',
      dayOffset: 2,
      hour: 14,
      hours: 2,
      min: 2,
      max: 4,
      intensity: '가볍게',
      fields: const {'경기 방식': '자유 연습', '모집 포지션': '무관'},
      title: '주말 슈팅 연습 같이 해요',
      body: '이촌한강공원 코트에서 자유투·레이업 위주로 가볍게 연습해요. 초보도 편하게 오세요.',
      equipment: '농구화 · 물 · 개인 수건',
    ),
    make(
      key: 'nodeul-5k',
      sport: '런닝',
      placeName: '노들섬',
      author: 'demo-running-seoul',
      dayOffset: 1,
      hour: 7,
      hours: 1,
      min: 2,
      max: 8,
      intensity: '가볍게',
      fields: const {'목표 거리': '5km', '목표 페이스': '6~7분/km', '운동 방식': '조깅'},
      title: '노들섬 아침 5km 조깅',
      body: '출근 전에 노들섬 한 바퀴 돌아요. 대화 가능한 속도로 천천히 달립니다.',
      equipment: '러닝화 · 물',
      participants: const ['demo-running-easy'],
    ),
    make(
      key: 'banpo-10k',
      sport: '런닝',
      placeName: '반포한강공원',
      author: 'demo-running',
      dayOffset: 3,
      hour: 20,
      hours: 1,
      min: 3,
      max: 10,
      intensity: '보통',
      fields: const {'목표 거리': '10km', '목표 페이스': '5~6분/km', '운동 방식': '자유 러닝'},
      title: '반포 야간 10km 러닝크루',
      body: '반포한강공원에서 10km 함께 달려요. 중간에 한 번 쉬고, 끝나고 같이 스트레칭해요.',
      equipment: '러닝화 · 물 · 반사 조끼(있으면)',
      participants: const ['demo-running-seoul', 'demo-running-easy'],
    ),
    make(
      key: 'boramae-futsal',
      sport: '축구',
      placeName: '보라매공원',
      author: 'demo-soccer',
      dayOffset: 4,
      hour: 18,
      hours: 2,
      min: 8,
      max: 12,
      intensity: '보통',
      fields: const {'경기 방식': '5대5', '모집 포지션': '무관'},
      title: '보라매 풋살 5대5 한 판',
      body: '보라매공원 인조잔디에서 5대5 풋살 해요. 조끼는 준비해둘게요.',
      equipment: '풋살화 · 물',
    ),
    make(
      key: 'hyochang-11v11',
      sport: '축구',
      placeName: '효창운동장',
      author: 'demo-soccer',
      dayOffset: 6,
      hour: 10,
      hours: 2,
      min: 14,
      max: 22,
      intensity: '강하게',
      fields: const {'경기 방식': '11대11', '모집 포지션': 'DF'},
      title: '효창 11대11 정규 경기 수비수 구해요',
      body: '주말 오전 11대11 경기에 수비수가 부족해요. 경기 경험 있으신 분 환영합니다.',
      equipment: '축구화 · 정강이 보호대',
      extras: const ['경기 전 20분 함께 준비운동'],
    ),
  ];
}
