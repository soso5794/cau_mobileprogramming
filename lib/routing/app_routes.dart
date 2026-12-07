import '../recruitment/recruitment_location.dart';

/// 화면 주소와 종목 URL 식별자를 한 곳에서 관리한다.
abstract final class AppRoutes {
  static const demo = '/demo';
  static const admin = '/admin';
  static const operatorLogin = '/operator-login';
  static const reset = '/password-reset';
  static const onboarding = '/onboarding';
  static const editProfile = '/me/edit';
  static const settings = '/me/settings';
  static const notificationInbox = '/me/inbox';
  static const notifications = '/me/settings/notifications';
  static const teams = '/me/teams';
  static const applications = '/me/applications';
  static const login = '/login';
  static const signup = '/signup';
  static const sports = '/sports'; // 홈 대시보드 (기존 주소 유지)
  static const match = '/match'; // 이전 링크 호환
  static const community = '/community';
  static const mates = '/community/mates';
  static const qrAttendance = '/community/qr';
  static const map = '/map';
  static const ranking = '/ranking';
  static const me = '/me';
  static const runningRecords = '/me/running-records';
  static const runningSession = '/running';

  // 기존 기능 경로는 하위 페이지로 유지한다.
  static const plan = '/plan';
  static const analysis = '/analysis';
  static const ai = '/ai';
  static const planPage = '/me/plan';
  static const analysisPage = '/me/analysis';
  static const aiPage = '/me/ai';
  static const weatherPage = '/me/weather';

  static const signupName = 'signup';
  static const locationsName = 'locations';
  static const setupName = 'sport-setup';

  static const sportLabels = {
    'basketball': '농구',
    'running': '런닝',
    'soccer': '축구',
    'sailing': '요트',
    'hiking': '등산',
    'kayaking': '카약',
    'cycling': '자전거',
  };

  /// 종목별 자주 가는 위치 화면 / 종목 정보 입력 화면 주소.
  static String locationsPath(String sport) =>
      '/sports/${sportId(sport)}/locations';
  static String setupPath(String sport, {bool isNew = false}) =>
      '/sports/${sportId(sport)}/setup${isNew ? '?new=1' : ''}';

  /// [at]을 주면 지도에서 고른 장소(이름·좌표·주소)를 주소창 쿼리로 넘겨 작성 화면에 미리 채운다.
  static String recruitmentCreate(String sport, {RecruitmentLocation? at}) {
    final path = '/community/${sportId(sport)}/create';
    if (at == null || !at.isValid) return path;
    return Uri(
      path: path,
      queryParameters: {
        'place': at.name,
        'lat': '${at.latitude}',
        'lng': '${at.longitude}',
        if (at.address.isNotEmpty) 'addr': at.address,
      },
    ).toString();
  }

  /// 위 쿼리를 다시 장소로. 값이 이상하면(직접 주소를 고친 경우 등) null.
  static RecruitmentLocation? locationFromQuery(Map<String, String> q) {
    final name = q['place']?.trim() ?? '';
    final lat = double.tryParse(q['lat'] ?? '');
    final lng = double.tryParse(q['lng'] ?? '');
    if (name.isEmpty || lat == null || lng == null) return null;
    final at = RecruitmentLocation(
      name: name,
      latitude: lat,
      longitude: lng,
      address: q['addr'] ?? '',
    );
    return at.isValid ? at : null;
  }

  static String sportId(String label) =>
      sportLabels.entries.firstWhere((entry) => entry.value == label).key;

  /// 로그인 후 돌아갈 주소는 앱 안의 보호된 경로만 허용한다.
  static String? safeReturnTo(String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        !value.startsWith('/') ||
        value.contains('\\')) {
      return null;
    }
    const staticPaths = [
      admin,
      sports,
      match,
      community,
      mates,
      qrAttendance,
      map,
      ranking,
      me,
      runningRecords,
      runningSession,
      plan,
      analysis,
      ai,
      planPage,
      analysisPage,
      aiPage,
      weatherPage,
      editProfile,
      settings,
      notifications,
      notificationInbox,
      teams,
      applications,
    ];
    if (staticPaths.contains(uri.path) ||
        RegExp(r'^/me/running-records/[^/]+$').hasMatch(uri.path) ||
        RegExp(r'^/sports/[^/]+/(locations|setup)$').hasMatch(uri.path) ||
        RegExp(
          r'^/community/(posts/[^/]+|[^/]+(?:/create)?)$',
        ).hasMatch(uri.path) ||
        RegExp(r'^/admin/member/[^/]+$').hasMatch(uri.path)) {
      return uri.toString();
    }
    return null;
  }

  static Map<String, String> returnQuery(String? value) {
    final target = safeReturnTo(value);
    return target == null ? {} : {'from': target};
  }
}
