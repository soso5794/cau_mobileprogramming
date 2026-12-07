import 'package:exercise_assist/l10n/app_localizations.dart';
import '../map/map_attribution.dart';
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

import '../community/community_data.dart';
import '../map/location_service.dart';
import '../map/resilient_tile_layer.dart';
import '../map/place_sheet.dart';
import '../map/recruitment_pins.dart';
import '../map/sport_place.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import '../recruitment/place_search_service.dart';
import '../recruitment/recruitment_location.dart';
import '../routing/app_routes.dart';

/// 지도 탭: 종목별 운동 장소를 실제 지도(OpenStreetMap) 위에 보여준다.
///
/// - [8강 packages] flutter_map + latlong2 (API 키가 필요 없는 오픈 지도)
/// - [8강 packages] geolocator 로 지도 진입 시 현재 위치 표시, 버튼으로 다시 조회
/// - [6강 async]   마커를 누르면 그 좌표의 실시간 날씨를 받아 운동 지수 표시
/// - [5강 state]   저장한 장소는 AppState(Provider)에 넣어 다른 화면과 공유
/// - 장소·주소 검색: 모집글 장소 선택과 같은 PlaceSearchService
///   (Flutter → 로컬 Node 서버 /api/places/search → Geoapify, 키는 server/.env)
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.searchService});

  /// 테스트에서 가짜 검색 서비스를 넣기 위한 자리. 평소에는 null → 기본 서비스.
  final PlaceSearchService? searchService;

  /// 위젯 테스트에서는 네트워크 타일을 끈다. (테스트는 인터넷에 의존하지 않는다)
  static bool showTiles = true;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  final Set<String> _postSports = {}; // 비어 있으면 전체 모집글
  GeoPoint? _me;
  bool _locating = false;
  bool _mapReady = false;
  bool _tabActive = false;
  bool _showPosts = true; // 모집글 핀 표시 여부
  double _zoom = 12; // 확대 정도: 가까이 보면 마커 아래 장소 이름을 보여준다 (네이버지도식)
  String? _selectedId; // 마지막으로 누른 장소 (이름표를 항상 표시)

  // ── 필터 ──
  // 기본 화면은 "모집글만". 장소(농구장·축구장·러닝 스팟)는 켠 종류만 보인다.
  final Set<String> _layers = {};
  _PostPeriod _period = _PostPeriod.all;

  // ── 지도 화면 범위: OSM 코트(수백 곳)는 화면 안 + 확대했을 때만 그린다 ──
  static const _osmZoom = 13.0;
  static const _osmMarkerLimit = 150;
  GeoPoint _center = SportPlaces.defaultCenter;
  LatLngBounds? _bounds;
  Timer? _cameraDebounce;

  // ── 장소·주소 검색 상태 ──
  final _query = TextEditingController();
  late final PlaceSearchService _search =
      widget.searchService ?? PlaceSearchService();
  List<RecruitmentLocation> _results = [];
  RecruitmentLocation? _picked; // 검색으로 고른 장소 (빨간 핀)
  final _searchedByName = <String, RecruitmentLocation>{}; // 내 장소에서 다시 찾기용
  bool _searching = false;
  int _searchRevision = 0;
  String? _searchMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // StatefulShellRoute keeps inactive tabs mounted with TickerMode disabled.
    final active = TickerMode.valuesOf(context).enabled;
    final entering = active && !_tabActive;
    _tabActive = active;
    if (entering && _mapReady) _locateAfterFrame();
  }

  void _locateAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tabActive && _mapReady) unawaited(_locate(zoom: 13));
    });
  }

  @override
  void dispose() {
    _cameraDebounce?.cancel();
    _map.dispose();
    _query.dispose();
    if (widget.searchService == null) _search.close();
    super.dispose();
  }

  Future<void> _runSearch() async {
    if (_searching) return;
    final revision = ++_searchRevision;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchMessage = null;
      _results = [];
    });
    try {
      final results = await _search.search(_query.text);
      if (!mounted || revision != _searchRevision) return;
      setState(() {
        _results = results;
        if (results.isEmpty) {
          _searchMessage = '검색 결과가 없어요. 다른 장소명이나 주소로 검색해보세요.';
        }
      });
    } on PlaceSearchFailure catch (e) {
      if (mounted && revision == _searchRevision) {
        setState(() => _searchMessage = e.message);
      }
    } finally {
      if (mounted && revision == _searchRevision) {
        setState(() => _searching = false);
      }
    }
  }

  void _clearSearch() {
    _searchRevision++;
    _searching = false;
    _query.clear();
    setState(() {
      _results = [];
      _picked = null;
      _searchMessage = null;
    });
  }

  /// 검색 결과 선택 → 지도 이동 + 빨간 핀. 날씨는 핀을 누르면 기존 시트로 본다.
  void _pickResult(RecruitmentLocation location) {
    setState(() {
      _picked = location;
      _results = [];
      _searchedByName[location.name] = location;
    });
    _map.move(_latLng(location.latitude, location.longitude), 16);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText('${location.name} · 빨간 핀을 누르면 날씨와 운동 지수를 볼 수 있어요.'),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  /// 검색한 장소를 기존 PlaceSheet(날씨·지수·즐겨찾기)에서 쓸 수 있게 변환.
  SportPlace _asSportPlace(
    RecruitmentLocation location, {
    String id = 'search',
    List<String> sports = SportPlaces.mapSports,
    String kind = '검색 결과',
  }) => SportPlace(
    id: id,
    name: location.name,
    area: location.address.isEmpty ? '검색한 장소' : location.address,
    latitude: location.latitude,
    longitude: location.longitude,
    sports: sports,
    kind: kind,
  );

  /// 검색으로 찾아 저장한 장소(카탈로그에 없는 곳)를 지도 마커용 SportPlace로.
  SportPlace _savedAsPlace(RecruitmentLocation at, List<String> sports) =>
      _asSportPlace(at, id: 'saved-${at.name}', sports: sports, kind: '내 장소');

  static LatLng _latLng(double lat, double lng) => LatLng(lat, lng);

  double? _distanceTo(SportPlace place) => _me == null
      ? null
      : distanceKm(_me!, GeoPoint(place.latitude, place.longitude));

  Future<void> _locate({double zoom = 14}) async {
    if (_locating) return;
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _locating = true);
    try {
      final me = await app.locationService.current();
      if (!mounted || !_tabActive) return;
      setState(() => _me = me);
      _map.move(_latLng(me.latitude, me.longitude), zoom);
    } on LocationFailure catch (e) {
      if (mounted && _tabActive) {
        messenger.showSnackBar(SnackBar(content: AppText(e.message)));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _open(SportPlace place) {
    final app = context.read<AppState>();
    setState(() => _selectedId = place.id);
    _map.move(
      _latLng(place.latitude, place.longitude),
      _map.camera.zoom < 14 ? 14 : _map.camera.zoom,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PlaceSheet(
        place: place,
        service: app.weatherService,
        // 종목 하나만 선택했을 때만 장소 시트의 종목을 좁힌다.
        sport: _postSports.length == 1 && place.supports(_postSports.single)
            ? _postSports.single
            : null,
        distanceKm: _distanceTo(place),
      ),
    );
  }

  /// 지도에 좌표가 없는(직접 입력한) 장소까지 포함한 "내 장소" 목록.
  void _openSaved() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final app = sheetContext.watch<AppState>();
        final entries = [
          for (final sport in sportsInDisplayOrder(app.selectedSports))
            for (final name in app.locationsOf(sport))
              (sport: sport, name: name),
        ];
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const AppText(
                '내 운동 장소',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: AppText(
                    '아직 저장한 장소가 없어요. 지도에서 마커를 눌러 저장하거나, '
                    '주간 계획이나 운동 분석에서 자주 가는 위치를 등록하면 여기에 표시돼요.',
                  ),
                ),
              for (final e in entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(sportIcon(e.sport), color: sportColor(e.sport)),
                  title: AppText(
                    e.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: AppText(
                    SportPlaces.byName(e.name) != null ||
                            app.savedPlace(e.name) != null ||
                            _searchedByName.containsKey(e.name)
                        ? '${e.sport} · 지도에서 보기'
                        : '${e.sport} · 운동 분석 보기',
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    final place = SportPlaces.byName(e.name);
                    final searched = _searchedByName[e.name];
                    // 앱을 다시 켜도 남아 있는 저장 좌표 (회원 정보에 저장됨)
                    final stored = app.savedPlace(e.name);
                    if (place != null) {
                      _open(place);
                    } else if (stored != null) {
                      _open(_savedAsPlace(stored, [e.sport]));
                    } else if (searched != null) {
                      _pickResult(searched);
                      _open(_asSportPlace(searched));
                    } else {
                      // 좌표가 없는 장소는 기존처럼 운동 분석 화면으로.
                      app.selectTarget(e.sport, e.name);
                      context.go(AppRoutes.analysisPage);
                    }
                  },
                ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  context.go(AppRoutes.planPage);
                },
                icon: const Icon(Icons.edit_location_alt_outlined),
                label: const AppText('주간 계획에서 위치 등록'),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 모집글 핀을 누르면: 그 장소의 모집글 목록 → 누르면 기존 모집글 상세 화면.
  void _openPosts(RecruitmentPin pin) {
    _map.move(
      _latLng(pin.latitude, pin.longitude),
      _map.camera.zoom < 15 ? 15 : _map.camera.zoom,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              AppText(
                pin.place,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              AppText(
                '모집 중인 글 ${pin.posts.length}개',
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              for (final post in pin.posts)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    key: ValueKey('map-post-${post.id}'),
                    leading: Icon(
                      sportIcon(post.sport),
                      color: sportColor(post.sport),
                    ),
                    title: Text(
                      post.isDemo || post.id.startsWith('sample-member-')
                          ? context.tr(post.title)
                          : post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: AppText(
                      '${post.time}\n${post.people} · ${post.sourceLabel}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      context.push('/community/posts/${post.id}');
                    },
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _open(
                          SportPlace(
                            id: 'posts',
                            name: pin.place,
                            area: '모집글 장소',
                            latitude: pin.latitude,
                            longitude: pin.longitude,
                            sports:
                                SportPlaces.mapSports.contains(pin.mainSport)
                                ? [pin.mainSport]
                                : SportPlaces.mapSports,
                            kind: '모집 장소',
                          ),
                        );
                      },
                      icon: const Icon(Icons.wb_sunny_outlined),
                      label: const AppText('이곳 날씨'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push(
                          AppRoutes.recruitmentCreate(pin.mainSport),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const AppText('모집글 쓰기'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isSaved(AppState app, SportPlace place) =>
      place.sports.any((s) => app.locationsOf(s).contains(place.name));

  /// 장소 필터 이름 (종목 → 장소 종류)
  static const _layerLabel = {'농구': '농구장', '축구': '축구장', '런닝': '러닝 스팟'};

  void _onCamera(MapCamera camera, bool _) {
    final before = _zoom >= 13.5, after = camera.zoom >= 13.5;
    final hintChanged = (_zoom < _osmZoom) != (camera.zoom < _osmZoom);
    _zoom = camera.zoom;
    if ((before != after || hintChanged) && mounted) setState(() {});
    // 끌고 있는 동안 매 프레임 다시 그리지 않도록, 멈춘 뒤 0.2초에 한 번만 범위를 갱신
    _cameraDebounce?.cancel();
    _cameraDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      setState(() {
        _center = GeoPoint(camera.center.latitude, camera.center.longitude);
        _bounds = camera.visibleBounds;
      });
    });
  }

  static bool _isOsm(SportPlace p) => p.source == 'OpenStreetMap';

  /// 지도에 그릴 장소 마커.
  /// 직접 고른 장소·러닝 스팟·공공데이터 시설(수십 곳)은 항상,
  /// OSM 코트(수백 곳)는 확대했을 때 화면 안에서 가까운 순 [_osmMarkerLimit]곳만.
  List<SportPlace> _markerPlaces(List<SportPlace> layerPlaces) {
    final bounds = _bounds;
    final osm = (_zoom < _osmZoom || bounds == null)
        ? <SportPlace>[]
        : [
            for (final p in layerPlaces)
              if (_isOsm(p) &&
                  bounds.contains(_latLng(p.latitude, p.longitude)))
                p,
          ];
    double d(SportPlace p) =>
        distanceKm(_center, GeoPoint(p.latitude, p.longitude));
    osm.sort((a, b) => d(a).compareTo(d(b)));
    return [
      for (final p in layerPlaces)
        if (!_isOsm(p)) p,
      ...osm.take(_osmMarkerLimit),
    ];
  }

  /// 마커 아이콘·장소 시트에 쓸 종목: 켜 둔 장소 필터 중 이 장소가 지원하는 첫 종목.
  String _layerSport(SportPlace place) => place.sports.firstWhere(
    _layers.contains,
    orElse: () => place.sports.first,
  );

  /// 기간 필터. 시작 시간이 없는 글은 '전체'에서만 보인다.
  bool _inPeriod(RecruitmentPreview post, DateTime now) {
    if (_period == _PostPeriod.all) return true;
    final start = post.recruitmentInput?.start;
    if (start == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    final days = _period == _PostPeriod.today ? 1 : 7;
    return !start.isBefore(today) &&
        start.isBefore(today.add(Duration(days: days)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    // 장소: 켜 둔 필터(농구장·축구장·러닝 스팟)의 장소만
    final layerPlaces = SportPlaces.forLayers(_layers);
    final markerPlaces = _markerPlaces(layerPlaces);
    final hasOsm = layerPlaces.any(_isOsm);
    // 아래 카드: 내 위치(없으면 지도 중심)에서 가까운 순 40곳
    final origin = _me ?? _center;
    double away(SportPlace p) =>
        distanceKm(origin, GeoPoint(p.latitude, p.longitude));
    final places = [...layerPlaces]..sort((a, b) => away(a).compareTo(away(b)));
    if (places.length > 40) places.removeRange(40, places.length);
    // 모집글: 종목·기간 필터
    final allPosts = [
      for (final post in app.members.operations.posts)
        if (_inPeriod(post, now) &&
            (_postSports.isEmpty || _postSports.contains(post.sport)))
          post,
    ];
    final pins = recruitmentPins(allPosts, now: now);
    final pinPostCount = pins.fold(0, (sum, p) => sum + p.posts.length);
    final unmapped = unmappedRecruitmentCount(allPosts, now: now);
    // 모집글 카드: 가까운 날짜 순
    final postCards =
        [
          for (final pin in pins)
            for (final post in pin.posts) (pin: pin, post: post),
        ]..sort((a, b) {
          final x = a.post.recruitmentInput?.start,
              y = b.post.recruitmentInput?.start;
          if (x == null || y == null) return x == null ? 1 : -1;
          return x.compareTo(y);
        });
    final savedCount = [
      for (final sport in app.selectedSports) ...app.locationsOf(sport),
    ].length;
    final shortViewport = MediaQuery.sizeOf(context).height < 500;
    final cardHeight = MediaQuery.textScalerOf(context)
        .scale(shortViewport ? 80 : 100)
        .clamp(shortViewport ? 80 : 100, 180)
        .toDouble();
    // 관심 종목과 무관하게 두 줄 모두 농구 → 러닝 → 축구 순서로 표시한다.
    final chips = SportPlaces.mapSports;
    final showLabels = _zoom >= 13.5;
    // 카탈로그에 없는 "내 장소"(검색해서 저장한 곳)도 ★ 마커로 보여준다.
    final savedExtra = [
      for (final e in app.savedPlacesOnMap)
        if (!markerPlaces.any((p) => p.name == e.place.name) &&
            e.sports.any(_layers.contains))
          _savedAsPlace(e.place, e.sports),
    ];
    final hint = _layers.isEmpty && _showPosts && pins.isEmpty && unmapped > 0
        ? _MapHintKind.unmapped
        : hasOsm && _zoom < _osmZoom
        ? _MapHintKind.zoom
        : null;

    // 네이버지도식 구성: 지도가 화면 전체, 그 위에 떠 있는 검색창·카테고리·버튼·장소 카드
    return Stack(
      children: [
        // ── 지도 (화면 전체) ──
        Positioned.fill(
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _latLng(
                SportPlaces.defaultCenter.latitude,
                SportPlaces.defaultCenter.longitude,
              ),
              initialZoom: 12,
              onMapReady: () {
                _mapReady = true;
                if (mounted && _tabActive) unawaited(_locate(zoom: 13));
              },
              minZoom: 6,
              maxZoom: 18,
              backgroundColor: const Color(0xFFF2EFE9),
              onPositionChanged: _onCamera,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              if (MapScreen.showTiles) const ResilientTileLayer(),
              MarkerLayer(
                markers: [
                  for (final place in markerPlaces)
                    Marker(
                      point: _latLng(place.latitude, place.longitude),
                      width: _PlaceMarker.width,
                      height: _PlaceMarker.height,
                      alignment: _PlaceMarker.anchor,
                      child: _PlaceMarker(
                        key: ValueKey('marker-${place.id}'),
                        name: place.name,
                        sport: _layerSport(place),
                        saved: _isSaved(app, place),
                        selected: place.id == _selectedId,
                        showLabel: showLabels || place.id == _selectedId,
                        onTap: () => _open(place),
                      ),
                    ),
                  for (final place in savedExtra)
                    Marker(
                      point: _latLng(place.latitude, place.longitude),
                      width: _PlaceMarker.width,
                      height: _PlaceMarker.height,
                      alignment: _PlaceMarker.anchor,
                      child: _PlaceMarker(
                        key: ValueKey('marker-${place.id}'),
                        name: place.name,
                        sport: _layerSport(place),
                        saved: true,
                        selected: place.id == _selectedId,
                        showLabel: showLabels || place.id == _selectedId,
                        onTap: () => _open(place),
                      ),
                    ),
                  if (_me != null)
                    Marker(
                      point: _latLng(_me!.latitude, _me!.longitude),
                      width: 44,
                      height: 44,
                      child: const IgnorePointer(
                        key: ValueKey('map-my-location'),
                        child: _MyLocationDot(),
                      ),
                    ),
                  if (_showPosts)
                    for (final pin in pins)
                      Marker(
                        point: _latLng(pin.latitude, pin.longitude),
                        width: 104,
                        height: 38,
                        alignment: Alignment.topCenter, // 말풍선 꼬리 끝이 좌표
                        child: _PostPinMarker(
                          key: ValueKey(
                            'post-pin-${pin.latitude.toStringAsFixed(4)},${pin.longitude.toStringAsFixed(4)}',
                          ),
                          pin: pin,
                          onTap: () => _openPosts(pin),
                        ),
                      ),
                  if (_picked != null)
                    Marker(
                      point: _latLng(_picked!.latitude, _picked!.longitude),
                      width: 46,
                      height: 46,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        key: const ValueKey('marker-search'),
                        onTap: () => _open(_asSportPlace(_picked!)),
                        child: const Icon(
                          Icons.location_on,
                          size: 46,
                          color: Color(0xFFE5483D),
                          shadows: [
                            Shadow(color: Colors.black38, blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        // ── 위: 떠 있는 검색창 + 카테고리 + 검색 결과 ──
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: _MapGlassSurface(
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        Icon(Icons.search, color: scheme.primary),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('map-search-field'),
                            controller: _query,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _runSearch(),
                            onChanged: (_) => setState(() {
                              _searchRevision++;
                              _searching = false;
                              _results = [];
                              _searchMessage = null;
                            }),
                            decoration: InputDecoration(
                              hintText: context.tr('장소, 주소 검색'),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        if (_query.text.isNotEmpty || _picked != null)
                          IconButton(
                            tooltip: context.tr('검색 지우기'),
                            onPressed: _clearSearch,
                            icon: Icon(
                              Icons.cancel,
                              color: scheme.outline,
                              size: 20,
                            ),
                          ),
                        IconButton(
                          key: const ValueKey('map-search-button'),
                          tooltip: context.tr('검색'),
                          onPressed: _searching ? null : _runSearch,
                          icon: _searching
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.arrow_forward_rounded,
                                  color: scheme.onSurface,
                                ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // 1줄: 모집글 필터 (표시 · 종목 · 기간)
                _ChipRow(
                  children: [
                    _MapChip(
                      key: const ValueKey('map-posts-toggle'),
                      icon: Icons.campaign_outlined,
                      iconColor: scheme.primary,
                      label: '모집글 $pinPostCount',
                      selected: _showPosts,
                      onTap: () => setState(() => _showPosts = !_showPosts),
                    ),
                    for (final sport in chips)
                      _MapChip(
                        key: ValueKey('map-post-sport-$sport'),
                        icon: sportIcon(sport),
                        iconColor: sportColor(sport),
                        selectionColor: sportColor(sport),
                        label: sport == '런닝' ? '러닝' : sport,
                        selected: _postSports.contains(sport),
                        onTap: () => setState(
                          () => _postSports.contains(sport)
                              ? _postSports.remove(sport)
                              : _postSports.add(sport),
                        ),
                      ),
                    _MapChip(
                      key: const ValueKey('map-post-period'),
                      icon: Icons.event_outlined,
                      iconColor: scheme.primary,
                      label: _period.label,
                      selected: _period != _PostPeriod.all,
                      onTap: () => setState(
                        () => _period =
                            _PostPeriod.values[(_period.index + 1) %
                                _PostPeriod.values.length],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // 2줄: 장소 필터 (켠 종류만 지도에 보임)
                _ChipRow(
                  children: [
                    for (final sport in SportPlaces.mapSports)
                      _MapChip(
                        key: ValueKey('map-layer-$sport'),
                        icon: sportIcon(sport),
                        iconColor: sportColor(sport),
                        selectionColor: sportColor(sport),
                        label: _layerLabel[sport] ?? sport,
                        selected: _layers.contains(sport),
                        onTap: () => setState(
                          () => _layers.contains(sport)
                              ? _layers.remove(sport)
                              : _layers.add(sport),
                        ),
                      ),
                    _MapChip(
                      icon: Icons.star_rounded,
                      iconColor: const Color(0xFFFFB800),
                      label: '내 장소 $savedCount',
                      selected: false,
                      onTap: _openSaved,
                    ),
                  ],
                ),
                if (_searchMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Material(
                      color: scheme.surface,
                      elevation: 2,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: AppText(
                          _searchMessage!,
                          style: TextStyle(fontSize: 12, color: scheme.error),
                        ),
                      ),
                    ),
                  ),
                if (_results.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Material(
                      elevation: 4,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(12),
                      color: scheme.surface,
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView(
                          key: const PageStorageKey('map-search-results'),
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          children: [
                            ListTile(
                              dense: true,
                              title: AppText(
                                '검색 결과 ${_results.length}곳',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: context.tr('결과 닫기'),
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(() => _results = []),
                              ),
                            ),
                            for (final (i, r) in _results.indexed)
                              ListTile(
                                key: ValueKey('search-result-$i'),
                                leading: Icon(
                                  Icons.place_outlined,
                                  color: scheme.primary,
                                ),
                                title: AppText(
                                  r.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: r.address.isEmpty
                                    ? null
                                    : AppText(
                                        r.address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                onTap: () => _pickResult(r),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // ── 아래: 일시 안내 · 출처 · 내 위치 버튼 · 장소 카드 ──
        Positioned(
          left: 0,
          right: 0,
          // Leave room for the filter rows in short landscape viewports.
          bottom:
              (shortViewport ? 4 : 8) + MediaQuery.paddingOf(context).bottom,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Align(
                            alignment: shortViewport
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: _MapHint(kind: hint, active: _tabActive),
                          ),
                          const MapAttribution(
                            alignment: Alignment.bottomLeft,
                            useSafeArea: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _MapGlassSurface(
                      borderRadius: BorderRadius.circular(100),
                      child: IconButton(
                        key: const ValueKey('map-locate-button'),
                        tooltip: context.tr('내 위치'),
                        onPressed: _locating ? null : _locate,
                        icon: _locating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(Icons.my_location, color: scheme.primary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                // 글자를 크게 설정해도 카드 안 글씨가 넘치지 않도록 높이를 함께 키운다
                height: cardHeight,
                // 장소 필터를 켜면 장소 카드, 아니면 모집글 카드
                child: _layers.isEmpty
                    ? (!_showPosts || postCards.isEmpty
                          ? const SizedBox.shrink()
                          : ListView.separated(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              itemCount: postCards.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, i) {
                                final e = postCards[i];
                                return _PostCard(
                                  key: ValueKey('map-post-card-${e.post.id}'),
                                  post: e.post,
                                  onTap: () => context.push(
                                    '/community/posts/${e.post.id}',
                                  ),
                                );
                              },
                            ))
                    : places.isEmpty
                    ? const SizedBox.shrink()
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: places.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, i) {
                          final place = places[i];
                          return _PlaceCard(
                            place: place,
                            distance: _distanceTo(place),
                            saved: _isSaved(app, place),
                            onTap: () => _open(place),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Only the map behind the surface is blurred; Material keeps ink and focus.
class _MapGlassSurface extends StatelessWidget {
  const _MapGlassSurface({
    required this.child,
    this.opacity = 0.58,
    this.color,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final Widget child;
  final double opacity;
  final Color? color;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: borderRadius,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.12),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Material(
          color: (color ?? Theme.of(context).colorScheme.surface).withValues(
            alpha: opacity,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius,
            side: BorderSide(
              color: Colors.white.withValues(alpha: 0.85),
              width: 1.2,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}

enum _MapHintKind {
  unmapped('위치 정보가 없는 모집글은 지도에 표시되지 않아요.'),
  zoom('확대하면 코트가 더 보여요.');

  const _MapHintKind(this.message);
  final String message;
}

/// A hint can appear once per tab visit, for at most four seconds.
class _MapHint extends StatefulWidget {
  const _MapHint({required this.kind, required this.active});

  final _MapHintKind? kind;
  final bool active;

  @override
  State<_MapHint> createState() => _MapHintState();
}

class _MapHintState extends State<_MapHint> {
  final _seen = <_MapHintKind>{};
  _MapHintKind? _visible;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_MapHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!widget.active) {
      _timer?.cancel();
      _visible = null;
      _seen.clear();
      return;
    }
    if (_visible == widget.kind) return;
    _timer?.cancel();
    _visible = null;
    final kind = widget.kind;
    if (kind == null || !_seen.add(kind)) return;
    _visible = kind;
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _visible = null);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    if (visible == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: _MapGlassSurface(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            context.tr(visible.message),
            key: const ValueKey('map-hint'),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// 모집글 기간 필터. 칩을 누를 때마다 전체 → 오늘 → 7일 이내 순으로 바뀐다.
enum _PostPeriod {
  all('기간 전체'),
  today('오늘'),
  week('7일 이내');

  const _PostPeriod(this.label);
  final String label;
}

/// 가로로 스크롤되는 알약 버튼 한 줄
class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 36,
    child: ListView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: children,
    ),
  );
}

/// 지도 아래 모집글 카드: 날짜·시간 / 제목·장소 / 인원 (알바몬·플랩식)
class _PostCard extends StatelessWidget {
  const _PostCard({super.key, required this.post, required this.onTap});
  final RecruitmentPreview post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 230,
      child: _MapGlassSurface(
        opacity: 0.82,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      sportIcon(post.sport),
                      size: 16,
                      color: sportColor(post.sport),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: AppText(
                        post.time,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  post.isDemo || post.id.startsWith('sample-member-')
                      ? context.tr(post.title)
                      : post.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        post.place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    AppText(
                      post.peopleLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 네이버지도식 카테고리 알약 버튼
class _MapChip extends StatelessWidget {
  const _MapChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.selectionColor,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedBackground = selectionColor ?? scheme.primary;
    // 이 지도 칩의 선택 배경은 검정 또는 종목 대표색이다.
    const selectedForeground = Colors.white;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: _MapGlassSurface(
        color: selected ? selectedBackground : null,
        opacity: selected ? 0.85 : 0.58,
        borderRadius: BorderRadius.circular(100),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? selectedForeground : iconColor,
                  ),
                  const SizedBox(width: 4),
                ],
                AppText(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selected ? selectedForeground : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 네이버지도식 장소 마커: 동그란 핀(종목 아이콘) + 꼬리 + 아래 장소 이름(흰 테두리 글씨).
/// 꼬리 끝이 정확히 좌표에 오도록 anchor를 계산한다.
class _PlaceMarker extends StatelessWidget {
  const _PlaceMarker({
    super.key,
    required this.name,
    required this.sport,
    required this.saved,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });
  final String name, sport;
  final bool saved, selected, showLabel;
  final VoidCallback onTap;

  static const double width = 112, height = 62, _pin = 32, _tail = 7;
  static final anchor = Marker.computePixelAlignment(
    width: width,
    height: height,
    left: width / 2,
    top: _pin + _tail,
  );

  @override
  Widget build(BuildContext context) {
    final color = sportColor(sport);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: _pin,
                height: _pin,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? const Color(0xFF1B1B1B) : Colors.white,
                    width: selected ? 3 : 2.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(sportIcon(sport), color: Colors.white, size: 17),
              ),
              if (saved)
                const Positioned(
                  right: -6,
                  top: -6,
                  child: Icon(
                    Icons.star_rounded,
                    color: Color(0xFFFFB800),
                    size: 18,
                    shadows: [Shadow(color: Colors.white, blurRadius: 2)],
                  ),
                ),
            ],
          ),
          CustomPaint(
            size: const Size(12, _tail),
            painter: _TailPainter(color),
          ),
          if (showLabel) _HaloText(name),
        ],
      ),
    );
  }
}

/// 지도 위 글씨: 흰 테두리를 둘러서 어떤 배경에서도 읽히게 (지도 앱의 라벨 방식)
class _HaloText extends StatelessWidget {
  const _HaloText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      height: 1.3,
    );
    return Stack(
      children: [
        AppText(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = Colors.white,
          ),
        ),
        AppText(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: const Color(0xFF222222)),
        ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

/// 현재 위치: 파란 점 + 연한 원 (지도 앱 공통 표현)
class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Color(0x332F80ED),
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: const Color(0xFF2F80ED),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
    ),
  );
}

/// 아래 장소 카드 (네이버지도 장소 카드처럼 흰 카드 + 이름·분류·거리)
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.distance,
    required this.saved,
    required this.onTap,
  });
  final SportPlace place;
  final double? distance;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 220,
      child: _MapGlassSurface(
        opacity: 0.82,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (saved)
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFB800),
                        size: 18,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                AppText(
                  distance == null
                      ? '${place.area} · ${place.kind}'
                      : '${formatDistance(distance!)} · ${place.kind}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    for (final sport in sportsInDisplayOrder(place.sports))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          sportIcon(sport),
                          size: 18,
                          color: sportColor(sport),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 모집 말풍선 핀: 채운 말풍선 + 아래 꼬리 (꼬리 끝이 좌표)
class _PostPinMarker extends StatelessWidget {
  const _PostPinMarker({super.key, required this.pin, required this.onTap});
  final RecruitmentPin pin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const color = Colors.white;
    // 같은 위치에 여러 종목이 있으면 기존 대표 종목 기준을 유지한다.
    final onColor = sportColor(pin.mainSport);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 5,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            // 글씨가 길거나 크게 설정돼도 말풍선 밖으로 넘치지 않게 줄여서 맞춘다
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(sportIcon(pin.mainSport), size: 14, color: onColor),
                  const SizedBox(width: 4),
                  AppText(
                    '모집 ${pin.posts.length}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: onColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          CustomPaint(size: const Size(10, 6), painter: _TailPainter(color)),
        ],
      ),
    );
  }
}
