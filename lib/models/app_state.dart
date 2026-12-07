import 'package:flutter/material.dart' show DateUtils;
import '../league/local_league.dart';
import '../calendar/workout_event.dart';
import '../ranking/ranking_data.dart';
import 'package:flutter/foundation.dart';

import '../ai/ai_gateway.dart';
import '../ai/ai_settings.dart';
import '../shared/network_status.dart';
import '../ai/openrouter_client.dart';
import '../ai/openrouter_gateway.dart';
import '../shared/app_mode.dart';
import '../shared/local_services.dart';
import '../map/location_service.dart';
import '../map/sport_place.dart';
import '../members/member_controller.dart';
import '../members/member_repository.dart';
import '../members/member_store.dart';
import '../weather/weather_service.dart';
import '../weather/weather_forecast.dart';
import '../recruitment/recruitment_location.dart';
import '../notifications/notification_center.dart';
import '../running/running_record_controller.dart';
import '../running/running_record_service.dart';
import '../running/demo_running_records.dart';
import '../running/running_session_controller.dart';
import '../running/run_location_source.dart';

/// 앱 전체가 공유하는 상태 (5강: ChangeNotifier + Provider 패턴)
///
/// 여러 화면(운동선택, 운동분석, Plan)이 같은 데이터를 봐야 하므로
/// 각 화면이 따로 들고 있지 않고 여기 한 곳에 모은다.
/// 값을 바꾼 뒤에는 반드시 notifyListeners()를 불러야 화면이 다시 그려진다.
class AppState extends ChangeNotifier {
  // ───────────────────────── 상수 ─────────────────────────
  static const List<String> allSports = [
    '농구',
    '런닝',
    '축구',
    '요트',
    '등산',
    '카약',
    '자전거',
  ];
  static const List<String> weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  AppState({
    MemberController? members,
    NotificationCenter? notifications,
    AiGateway? aiGateway,
    AiSettingsController? aiSettings,
    NetworkStatus? network,
    WeatherService? weatherService,
    WeatherService? calendarWeatherService,
    DateTime Function()? weatherClock,
    LocationService? locationService,
    RunningRecordController? runningRecords,
    RunLocationSource? runningLocationSource,
    RunningSessionController? runningSession,
    LocalLeague? league,
  }) : league = league ?? LocalLeague(),
       notifications = notifications ?? NotificationCenter(),
       runningRecords =
           runningRecords ??
           RunningRecordController(
             AndroidRunningRecords(),
             AndroidRunningRecords(),
             demoSamples: demoRunningRecords,
           ),
       aiSettings = aiSettings ?? AiSettingsController(),
       network = network ?? NetworkStatus(),
       weatherService = weatherService ?? OpenMeteoWeatherService(),
       calendarWeatherService =
           calendarWeatherService ?? OpenMeteoWeatherService(pastDays: 92),
       _weatherClock = weatherClock ?? DateTime.now,
       locationService = locationService ?? const GeolocatorLocationService(),
       members =
           members ??
           MemberController(MemberRepository(store: MemoryMemberStore())) {
    // AI: shared server mode → server proxy; local mode with a build-time
    // OpenRouter key → direct free models; otherwise rule-based fallback.
    this.aiGateway =
        aiGateway ??
        (useServer
            ? HttpAiGateway(replyLanguage: () => appLanguageCode)
            : OpenRouterClient.isConfigured
            ? OpenRouterAiGateway(
                settings: this.aiSettings,
                profileSummary: _aiProfileSummary,
              )
            : LocalAiGateway());
    this.aiSettings.load();
    this.members.addListener(_memberChanged);
    this.runningSession =
        runningSession ??
        RunningSessionController(
          this.runningRecords,
          location: runningLocationSource,
        );
    this.runningSession.addListener(notifyListeners);
    this.league.addListener(notifyListeners);
    this.runningRecords.addListener(notifyListeners);
    _syncLeague();
    if (this.members.ready) {
      _syncNotifications();
      _syncRunningRecords();
    }
  }
  final LocalLeague league;
  void _syncLeague() => league.bind(
    members.profile?.id,
    isOperator: members.isOperator,
    isDemo: members.profile?.isDemo ?? false,
    shared: members.sharedMode,
  );
  List<WorkoutEvent> get calendarEvents {
    final events = <String, WorkoutEvent>{
      for (final e in members.profile?.events ?? <WorkoutEvent>[]) e.id: e,
    };
    for (final e in [
      ...league.events(),
      ...runningCalendar(runningRecords.records),
    ]) {
      events[e.id] = e;
    }
    return events.values.toList()..sort((a, b) => a.start.compareTo(b.start));
  }

  List<SportRankingEntry> get localRankings => [
    // Legacy device-entered totals are retained; server totals are never used.
    if (!members.sharedMode) ...members.operations.sportRankings,
    ...league.standings(officialOnly: true),
    if (members.profile != null)
      ...runningStandings(
        runningRecords.records,
        members.profile!.id,
        members.profile!.nickname,
        demo: members.profile!.isDemo,
      ),
  ];
  final RunningRecordController runningRecords;
  late final RunningSessionController runningSession;
  void _syncRunningRecords() {
    final id = members.profile?.id;
    runningSession.bind(
      id == null ? null : '${members.sharedMode ? 'server' : 'local'}:$id',
      isDemo: members.profile?.isDemo ?? false,
    );
  }

  final MemberController members;
  final NotificationCenter notifications;
  late final AiGateway aiGateway;

  /// The user's saved AI preferences (model, tone, length, language).
  final AiSettingsController aiSettings;

  /// Presentation preference only; canonical sport values and accounts do not change.
  String appLanguageCode = 'ko';

  /// Internet status for the app-wide offline banner.
  final NetworkStatus network;
  bool get usesLocalAi => aiGateway is LocalAiGateway;

  /// True when the app talks to OpenRouter directly (multimodal photo scan).
  bool get usesOpenRouter => aiGateway is OpenRouterAiGateway;

  String? _aiProfileSummary() {
    final sports = members.profile?.sports ?? const <String>[];
    if (sports.isEmpty) return null;
    return 'favourite sports: ${sports.map((s) => aiSportNames[s] ?? s).join(', ')}';
  }

  final WeatherService weatherService;
  final WeatherService calendarWeatherService;
  final DateTime Function() _weatherClock;
  final LocationService locationService; // 지도 탭 "내 위치"
  final ValueNotifier<String> _auth = ValueNotifier('');
  String? _previousId;
  String? get loginId => members.profile?.id;
  String? get userName => members.profile?.nickname;
  Listenable get authChanges => _auth;
  void _syncNotifications() {
    notifications.observe(
      members.profile,
      members.operations,
      sharedMode: members.sharedMode,
      isOperator: members.isOperator,
    );
  }

  void _memberChanged() {
    _syncLeague();
    _syncRunningRecords();
    if (!members.busy) {
      if (members.error == null) {
        _syncNotifications();
      } else if (loginId == null || _previousId != loginId) {
        notifications.deactivate();
      }
    }
    if (_previousId != loginId) {
      currentSport = null;
      currentLocation = null;
      _plannerLocationSelections.clear();
      _locations.clear();
      _seeded.clear();
      _previousId = loginId;
    }
    _auth.value =
        '$loginId:${members.profile?.onboarding}:${members.isOperator}';
    notifyListeners();
  }

  Future<bool> logout() => members.logout();
  @override
  void dispose() {
    league.removeListener(notifyListeners);
    league.dispose();
    runningSession.removeListener(notifyListeners);
    runningSession.dispose();
    runningRecords.removeListener(notifyListeners);
    runningRecords.dispose();
    members.removeListener(_memberChanged);
    members.dispose();
    notifications.dispose();
    aiGateway.close();
    aiSettings.dispose();
    network.dispose();
    weatherService.close();
    if (!identical(calendarWeatherService, weatherService)) {
      calendarWeatherService.close();
    }
    _auth.dispose();
    super.dispose();
  }

  // ───────────────────────── 선호 운동 ─────────────────────────
  List<String> get selectedSports => members.profile?.sports ?? const [];
  Future<bool> setSelectedSports(List<String> sports) async {
    final p = members.profile;
    if (p == null) return false;
    final saved = await members.save(
      p.copyWith(
        sports: sports,
        favorites: p.favorites.intersection(sports.toSet()),
      ),
    );
    if (saved) {
      _plannerLocationSelections.removeWhere(
        (sport, _) => !sports.contains(sport),
      );
      if (!sports.contains(currentSport)) {
        currentSport = null;
        currentLocation = null;
      }
      notifyListeners();
    }
    return saved;
  }

  /// 새 운동을 추가하면서 그 운동의 추가 정보를 한 번에 저장한다.
  /// (저장 전까지는 기존 프로필이 바뀌지 않는다.)
  Future<bool> addSportWithPreference(
    String sport,
    Map<String, String> answers,
  ) async {
    final p = members.profile;
    if (p == null) return false;
    return members.save(
      p.copyWith(
        sports: p.sports.contains(sport) ? p.sports : [...p.sports, sport],
        answers: {...p.answers, sport: answers},
      ),
    );
  }

  Map<String, String> preferenceOf(String sport) =>
      members.profile?.answers[sport] ?? const {};
  bool hasPreference(String sport) =>
      members.profile?.answers.containsKey(sport) ?? false;
  Future<bool> saveSportPreference(
    String sport,
    Map<String, String> answers,
  ) async {
    final p = members.profile;
    if (p == null) return false;
    return members.save(p.copyWith(answers: {...p.answers, sport: answers}));
  }

  // ───────────────────────── 운동별 자주 가는 위치 ─────────────────────────
  final Map<String, List<String>> _locations = {};

  final Set<String> _seeded = {};

  /// 운동선택 탭이 없어도 주간 계획·분석이 동작하도록, 처음 조회할 때
  /// 프로필의 '주로 사용하는 장소'(없으면 '활동 지역')를 기본 위치로 넣어준다.
  void _seedLocations(String sport) {
    final common = members.profile?.common;
    if (common == null || !_seeded.add(sport)) return;
    final place = (common['place'] ?? '').trim();
    final region = (common['region'] ?? '').trim();
    var seed = place.isNotEmpty ? place : region;

    // 내장 데모 계정은 소개용 일반 장소명(예: '학교 야외 코트', '석촌호수')을
    // 사용하므로 좌표 기반 실제 예보를 조회할 수 없다. 데모 계정에 한해
    // 운동 종목별로 지도에 등록된 대표 장소를 기본값으로 제공한다.
    // 실제 사용자는 저장된 장소를 그대로 사용하며, 임의 좌표를 만들지 않는다.
    if (members.profile?.isDemo == true &&
        (seed.isEmpty || weatherPlaceForLocation(seed) == null)) {
      const demoWeatherLocations = <String, String>{
        '농구': '보라매공원',
        '런닝': '올림픽공원',
        '축구': '서울월드컵경기장 주변',
      };
      seed = demoWeatherLocations[sport] ?? '';
    }
    if (seed.isEmpty) return;
    final list = _locations.putIfAbsent(sport, () => []);
    if (!list.contains(seed)) list.add(seed);
  }

  List<String> locationsOf(String sport) {
    final saved = members.profile?.savedLocations[sport];
    if (saved != null && saved.isNotEmpty) return List.unmodifiable(saved);
    _seedLocations(sport);
    return List.unmodifiable(_locations[sport] ?? const []);
  }

  /// [at]이 있으면 좌표·주소도 함께 저장해서 지도에 ★로 다시 띄울 수 있다.
  Future<bool> addLocation(
    String sport,
    String location, {
    RecruitmentLocation? at,
  }) async {
    final p = members.profile;
    final name = location.trim();
    if (p == null || name.isEmpty || name.length > 120) return false;
    final list = locationsOf(sport);
    final coords = at != null && at.isValid && at.name.trim() == name
        ? at
        : null;
    if (list.contains(name) &&
        (coords == null || p.savedPlaces[name] != null)) {
      return true;
    }
    return members.save(
      p.copyWith(
        savedLocations: {
          ...p.savedLocations,
          sport: list.contains(name) ? list : [...list, name],
        },
        savedPlaces: coords == null ? null : {...p.savedPlaces, name: coords},
      ),
    );
  }

  /// 저장된 장소의 좌표 (없으면 null: 직접 입력한 이름만 있는 장소)
  RecruitmentLocation? savedPlace(String name) =>
      members.profile?.savedPlaces[name];

  /// 좌표가 있는 저장 장소들과, 그 장소를 저장한 종목 목록.
  List<({RecruitmentLocation place, List<String> sports})>
  get savedPlacesOnMap {
    final p = members.profile;
    if (p == null) return const [];
    return [
      for (final e in p.savedPlaces.entries)
        (
          place: e.value,
          sports: [
            for (final s in selectedSports)
              if (locationsOf(s).contains(e.key)) s,
          ],
        ),
    ].where((e) => e.sports.isNotEmpty).toList();
  }

  Future<bool> removeLocation(String sport, String location) async {
    final p = members.profile;
    if (p == null) return false;
    final remaining = {
      ...p.savedLocations,
      sport: locationsOf(sport).where((n) => n != location).toList(),
    };
    // 어느 종목에도 남아 있지 않으면 좌표도 지운다
    final stillUsed = remaining.values.any((names) => names.contains(location));
    final ok = await members.save(
      p.copyWith(
        savedLocations: remaining,
        savedPlaces: stillUsed ? null : ({...p.savedPlaces}..remove(location)),
      ),
    );
    if (ok) {
      if (_plannerLocationSelections[sport] == location) {
        _plannerLocationSelections.remove(sport);
      }
      if (currentSport == sport && currentLocation == location) {
        currentLocation = null;
      }
      notifyListeners();
    }
    return ok;
  }

  // ───────────────────────── 현재 분석 대상 ─────────────────────────
  String? currentSport;
  String? currentLocation;

  void selectTarget(String sport, String location) {
    currentSport = sport;
    currentLocation = location;
    if (locationsOf(sport).contains(location)) {
      _plannerLocationSelections[sport] = location;
    }
    notifyListeners();
  }

  /// 주간 계획에서 종목별로 선택한 장소. 분석 화면과 공유한다.
  final Map<String, String> _plannerLocationSelections = {};

  String? plannerLocationOf(String sport) {
    final options = locationsOf(sport);
    final selected = _plannerLocationSelections[sport];
    if (selected != null && options.contains(selected)) return selected;
    return preferredLocationOf(sport);
  }

  void selectPlannerLocation(String sport, String location) {
    if (!locationsOf(sport).contains(location)) return;
    _plannerLocationSelections[sport] = location;
    if (currentSport == sport) currentLocation = location;
    notifyListeners();
  }

  /// 분석·주간 계획·개인 플래너가 공통으로 사용할 장소를 반환한다.
  /// 현재 분석 화면에서 선택한 장소가 해당 운동에 저장되어 있으면 우선한다.
  String? preferredLocationOf(String sport) {
    final saved = locationsOf(sport);
    if (currentSport == sport &&
        currentLocation != null &&
        saved.contains(currentLocation)) {
      return currentLocation;
    }
    return saved.isEmpty ? null : saved.first;
  }

  /// 분석 화면에서 선택한 기준 시각(KST)을 주간 계획 표에도 적용한다.
  int weatherEvaluationHour = 18;

  void selectWeatherEvaluationHour(int hour) {
    if (![9, 12, 15, 18, 21].contains(hour) || weatherEvaluationHour == hour) {
      return;
    }
    weatherEvaluationHour = hour;
    notifyListeners();
  }

  // ───────────────────────── 공유 실시간 날씨 / 운동지수 ─────────────────────────
  // 지도 장소, 분석 화면, 주간 계획이 같은 좌표의 같은 예보 응답을 사용한다.
  // API 조회 실패나 좌표가 없는 장소는 점수를 만들지 않고 명시적으로 실패 처리한다.
  final Map<String, WeatherForecast> _weatherCache = {};
  final Map<String, Future<WeatherForecast>> _weatherRequests = {};
  final Map<String, WeatherForecast> _calendarWeatherCache = {};
  final Map<String, Future<WeatherForecast>> _calendarWeatherRequests = {};
  static const Duration _weatherCacheTtl = Duration(minutes: 15);

  WeatherPlace? weatherPlaceForLocation(String location) {
    final name = location.trim();
    if (name.isEmpty) return null;
    final sportPlace = SportPlaces.byName(name);
    if (sportPlace != null) return sportPlace.toWeatherPlace();
    for (final choice in WeatherPlace.choices) {
      if (choice.name == name) return choice;
    }
    // 앱 내에서 널리 사용되는 표기 차이만 제한적으로 별칭 처리한다.
    const aliases = <String, String>{
      '중앙대 서울캠퍼스 운동장': '중앙대 서울캠퍼스 주변',
      '여의도 한강공원': '여의도 한강공원 주변',
      '잠실종합운동장': '잠실종합운동장 주변',
      '부산 시민공원': '부산 시민공원 주변',
    };
    final alias = aliases[name];
    if (alias != null) {
      for (final choice in WeatherPlace.choices) {
        if (choice.name == alias) return choice;
      }
    }
    return null;
  }

  String _weatherKey(WeatherPlace place) =>
      '${place.latitude.toStringAsFixed(5)},${place.longitude.toStringAsFixed(5)}';

  Future<WeatherForecast> forecastForLocation(
    String location, {
    bool refresh = false,
  }) {
    final place = weatherPlaceForLocation(location);
    if (place == null) {
      return Future<WeatherForecast>.error(
        const WeatherFailure(
          '등록한 장소의 좌표를 찾지 못했어요. 지도에서 제공하는 장소를 선택해 저장해주세요. 임의 날씨는 생성하지 않습니다.',
        ),
      );
    }
    return forecastForPlace(place, refresh: refresh);
  }

  Future<WeatherForecast> forecastForPlace(
    WeatherPlace place, {
    bool refresh = false,
  }) => _forecastForPlace(
    place,
    refresh: refresh,
    service: weatherService,
    cache: _weatherCache,
    requests: _weatherRequests,
  );

  /// Calendar responses include the previous 92 days and must not share the
  /// seven-day forecast cache used by the map, analysis and planner.
  Future<WeatherForecast> calendarForecastForPlace(
    WeatherPlace place, {
    bool refresh = false,
  }) => _forecastForPlace(
    place,
    refresh: refresh,
    service: calendarWeatherService,
    cache: _calendarWeatherCache,
    requests: _calendarWeatherRequests,
    sameKstDay: true,
  );

  Future<WeatherForecast> _forecastForPlace(
    WeatherPlace place, {
    required bool refresh,
    required WeatherService service,
    required Map<String, WeatherForecast> cache,
    required Map<String, Future<WeatherForecast>> requests,
    bool sameKstDay = false,
  }) {
    final key = _weatherKey(place);
    final cached = cache[key];
    final now = _weatherClock().toUtc();
    if (!refresh &&
        cached != null &&
        now.difference(cached.fetchedAt) < _weatherCacheTtl &&
        (!sameKstDay ||
            DateUtils.isSameDay(
              now.add(const Duration(hours: 9)),
              cached.fetchedAt.toUtc().add(const Duration(hours: 9)),
            ))) {
      return Future.value(cached);
    }
    if (!refresh && requests.containsKey(key)) {
      return requests[key]!;
    }
    late final Future<WeatherForecast> request;
    request = service
        .fetch(place)
        .then((forecast) {
          if (identical(requests[key], request)) cache[key] = forecast;
          return forecast;
        })
        .whenComplete(() {
          // Do not return the removed Future: it is this request itself.
          if (identical(requests[key], request)) requests.remove(key);
        });
    requests[key] = request;
    return request;
  }

  /// 선택한 한국 시간의 예보가 존재할 때만 값을 반환한다. 범위 밖이면 null.
  WeatherSample? weatherAtKst(
    WeatherForecast forecast,
    DateTime date, {
    required int hour,
  }) => weatherSampleAtKst(forecast, date, hour: hour);

  int? exerciseScoreAtKst(
    String sport,
    WeatherForecast forecast,
    DateTime date, {
    required int hour,
  }) => exerciseScoreFromForecast(sport, forecast, date, hour: hour);

  List<int?> weeklyScoresFromForecast(
    String sport,
    WeatherForecast forecast, {
    DateTime? startDate,
    int hour = 18,
  }) {
    final start = startDate ?? koreaNow();
    return List<int?>.generate(7, (offset) {
      final date = DateTime(start.year, start.month, start.day + offset);
      return exerciseScoreAtKst(sport, forecast, date, hour: hour);
    });
  }
}
