import 'package:exercise_assist/l10n/app_localizations.dart';
import '../map/map_attribution.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../map/location_service.dart';
import '../map/resilient_tile_layer.dart';
import '../map/sport_place.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import 'place_search_service.dart';
import 'recruitment_location.dart';

class PlacePickerScreen extends StatefulWidget {
  const PlacePickerScreen({
    super.key,
    this.initial,
    this.initialName = '',
    this.service,
    this.initialSport,
  });
  final RecruitmentLocation? initial;
  final String initialName;
  final PlaceSearchService? service;
  final String? initialSport;
  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  final _query = TextEditingController();
  late final _name = TextEditingController(
    text: widget.initial?.name ?? widget.initialName,
  );
  final _map = MapController();
  late final _searchService = widget.service ?? PlaceSearchService();
  late LatLng? _pin = widget.initial == null
      ? null
      : LatLng(widget.initial!.latitude, widget.initial!.longitude);
  late String _address = widget.initial?.address ?? '';
  List<RecruitmentLocation> _results = [];
  bool _busy = false, _ready = false, _locating = false;
  GeoPoint? _me;
  late String? _sport = SportPlaces.mapSports.contains(widget.initialSport)
      ? widget.initialSport
      : null;
  String? _message;
  int _searchRevision = 0;
  // 지도 중심: 가까운 장소부터 보여주기 위해 (움직임이 멈춘 뒤에만 갱신)
  GeoPoint _center = SportPlaces.defaultCenter;
  Timer? _cameraDebounce;

  static const _layerLabel = {'농구': '농구장', '축구': '축구장', '런닝': '러닝 스팟'};

  void _onCamera(MapCamera camera, bool _) {
    _cameraDebounce?.cancel();
    _cameraDebounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(
          () => _center = GeoPoint(
            camera.center.latitude,
            camera.center.longitude,
          ),
        );
      }
    });
  }

  /// 선택한 종목의 장소(농구장·축구장·러닝 스팟, 전체면 모두)를 [origin]에서 가까운 순으로.
  List<SportPlace> _placesNear(GeoPoint origin) {
    final list = [
      for (final place in SportPlaces.everything)
        if (_sport == null || place.supports(_sport!)) place,
    ];
    double d(SportPlace p) =>
        distanceKm(origin, GeoPoint(p.latitude, p.longitude));
    list.sort((a, b) => d(a).compareTo(d(b)));
    return list;
  }

  @override
  void dispose() {
    _cameraDebounce?.cancel();
    _query.dispose();
    _name.dispose();
    _map.dispose();
    if (widget.service == null) _searchService.close();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy) return;
    final revision = ++_searchRevision;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
      _results = [];
    });
    try {
      final results = await _searchService.search(_query.text);
      if (!mounted || revision != _searchRevision) return;
      setState(() {
        _results = results;
        if (results.isEmpty) _message = '검색 결과가 없어요. 주소를 바꾸거나 지도에서 직접 선택해주세요.';
      });
    } on PlaceSearchFailure catch (e) {
      if (mounted && revision == _searchRevision) {
        setState(() => _message = e.message);
      }
    } finally {
      if (mounted && revision == _searchRevision) setState(() => _busy = false);
    }
  }

  void _pickResult(RecruitmentLocation location) {
    _searchRevision++;
    _busy = false;
    final point = LatLng(location.latitude, location.longitude);
    setState(() {
      _pin = point;
      _name.text = location.name;
      _address = location.address;
      _results = [];
      _message = null;
    });
    if (_ready) _map.move(point, 16);
  }

  Future<void> _locate() async {
    if (_locating) return;
    final service = context.read<AppState>().locationService;
    setState(() {
      _locating = true;
      _message = null;
    });
    try {
      final me = await service.current();
      if (!mounted) return;
      setState(() => _me = me);
      if (_ready) _map.move(LatLng(me.latitude, me.longitude), 14);
    } on LocationFailure catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _pickSportPlace(SportPlace place) {
    // 공공데이터 장소는 도로명 주소가 있고, 직접 고른 장소는 대략적인 좌표와 구 이름만 있다.
    _pickResult(
      RecruitmentLocation(
        name: place.name,
        address: place.address.isNotEmpty
            ? place.address
            : '서울 ${place.area} · ${place.kind}',
        latitude: place.latitude,
        longitude: place.longitude,
      ),
    );
  }

  void _pickPin(LatLng point) {
    _searchRevision++;
    _busy = false;
    // Moving a pin must invalidate any old geocoded address and name.
    setState(() {
      _pin = point;
      _address = '';
      _name.clear();
      _results = [];
      _message = null;
    });
  }

  void _confirm() {
    final pin = _pin;
    if (pin == null) return;
    final location = RecruitmentLocation(
      name: _name.text.trim(),
      address: _address,
      latitude: pin.latitude,
      longitude: pin.longitude,
    );
    if (!location.isValid) {
      setState(() => _message = '장소명과 지도 위치를 확인해주세요.');
      return;
    }
    Navigator.of(context).pop(location);
  }

  @override
  Widget build(BuildContext context) {
    final pin = _pin;
    // 지도 마커: 지도 중심에서 가까운 150곳 / 아래 목록: 내 위치(없으면 지도 중심)에서 가까운 30곳
    final markerPlaces = _placesNear(_center).take(150).toList();
    final places = _placesNear(_me ?? _center).take(30).toList();
    return Scaffold(
      appBar: AppBar(title: const AppText('운동 장소 선택')),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _query,
                        onChanged: (_) => setState(() {
                          _searchRevision++;
                          _busy = false;
                          _results = [];
                        }),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _search(),
                        decoration: InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: context.tr('장소명 또는 주소 검색'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _busy ? null : _search,
                      child: const AppText('검색'),
                    ),
                  ],
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_results.isNotEmpty)
                SizedBox(
                  height: 144,
                  child: ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (_, i) {
                      final r = _results[i];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined),
                        title: AppText(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: AppText(
                          r.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _pickResult(r),
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final sport in <String?>[
                              null,
                              ...SportPlaces.mapSports,
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  key: ValueKey(
                                    'picker-layer-${sport ?? 'all'}',
                                  ),
                                  label: AppText(
                                    sport == null
                                        ? '전체'
                                        : _layerLabel[sport] ?? sport,
                                  ),
                                  selected: _sport == sport,
                                  selectedColor: filterSelectionColor(
                                    sport ?? '전체',
                                  ),
                                  labelStyle:
                                      _sport == sport &&
                                          filterSelectionColor(sport ?? '전체') !=
                                              null
                                      ? TextStyle(
                                          color: sportSelectionForeground(
                                            filterSelectionColor(
                                              sport ?? '전체',
                                            )!,
                                          ),
                                        )
                                      : null,
                                  checkmarkColor:
                                      filterSelectionColor(sport ?? '전체') ==
                                          null
                                      ? null
                                      : sportSelectionForeground(
                                          filterSelectionColor(sport ?? '전체')!,
                                        ),
                                  avatar: sport == null
                                      ? null
                                      : Icon(
                                          sportIcon(sport),
                                          color: _sport == sport
                                              ? sportSelectionForeground(
                                                  sportColor(sport),
                                                )
                                              : sportColor(sport),
                                          size: 18,
                                        ),
                                  onSelected: (_) =>
                                      setState(() => _sport = sport),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('내 위치'),
                      onPressed: _locating ? null : _locate,
                      icon: _locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 360,
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: widget.initial == null
                        ? LatLng(
                            SportPlaces.defaultCenter.latitude,
                            SportPlaces.defaultCenter.longitude,
                          )
                        : LatLng(
                            widget.initial!.latitude,
                            widget.initial!.longitude,
                          ),
                    initialZoom: widget.initial == null ? 12 : 16,
                    minZoom: 6,
                    maxZoom: 18,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onMapReady: () {
                      _ready = true;
                    },
                    onPositionChanged: _onCamera,
                    onTap: (_, point) => _pickPin(point),
                  ),
                  children: [
                    const ResilientTileLayer(), // 지도 탭과 같은 지도 그림
                    MarkerLayer(
                      markers: [
                        for (final place in markerPlaces)
                          Marker(
                            point: LatLng(place.latitude, place.longitude),
                            width: 40,
                            height: 40,
                            child: GestureDetector(
                              key: ValueKey('picker-marker-${place.id}'),
                              onTap: () => _pickSportPlace(place),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: sportColor(
                                    _sport ?? place.sports.first,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  sportIcon(_sport ?? place.sports.first),
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        if (_me != null)
                          Marker(
                            point: LatLng(_me!.latitude, _me!.longitude),
                            width: 24,
                            height: 24,
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF2F80ED),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        if (pin != null)
                          Marker(
                            point: pin,
                            width: 42,
                            height: 42,
                            child: const IgnorePointer(
                              child: Icon(
                                Icons.location_on,
                                size: 42,
                                color: Colors.red,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const MapAttribution(),
                  ],
                ),
              ),
              if (places.isNotEmpty)
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    itemCount: places.length,
                    itemBuilder: (_, i) {
                      final place = places[i];
                      return ListTile(
                        key: ValueKey('picker-place-${place.id}'),
                        dense: true,
                        leading: Icon(
                          sportIcon(_sport ?? place.sports.first),
                          color: sportColor(_sport ?? place.sports.first),
                        ),
                        title: AppText(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: AppText(
                          [
                            place.area,
                            place.kind,
                            formatDistance(
                              distanceKm(
                                _me ?? _center,
                                GeoPoint(place.latitude, place.longitude),
                              ),
                            ),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _pickSportPlace(place),
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText(
                      pin == null
                          ? '지도를 확대하거나 이동한 뒤 원하는 위치를 눌러주세요.'
                          : '선택한 좌표: ${pin.latitude.toStringAsFixed(5)}, ${pin.longitude.toStringAsFixed(5)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_address.isNotEmpty)
                      AppText(
                        _address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    TextField(
                      controller: _name,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: context.tr('모집글에 표시할 장소명'),
                        hintText: context.tr('예: 중앙대학교 농구장'),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_message != null)
                      AppText(
                        _message!,
                        maxLines: 3,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    const AppText(
                      '지도: OpenStreetMap · 검색: Geoapify',
                      style: TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    FilledButton(
                      onPressed: pin == null || _name.text.trim().isEmpty
                          ? null
                          : _confirm,
                      child: const AppText('이 장소로 설정하기'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
