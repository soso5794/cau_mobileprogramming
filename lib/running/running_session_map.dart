import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../map/map_attribution.dart';
import '../map/resilient_tile_layer.dart';
import 'running_record.dart';

/// Live map: keep the runner centred until they choose to explore the map.
class RunningSessionMap extends StatefulWidget {
  const RunningSessionMap({
    super.key,
    required this.position,
    required this.heading,
    required this.northUp,
    required this.onToggleOrientation,
    required this.points,
    required this.live,
    required this.locating,
    required this.onLocate,
    this.tileProvider,
  });
  final LatLng? position;
  final double? heading;
  final bool northUp;
  final VoidCallback onToggleOrientation;
  final List<RunningPoint> points;
  final bool live, locating;
  final VoidCallback onLocate;
  final TileProvider? tileProvider;

  @override
  State<RunningSessionMap> createState() => _RunningSessionMapState();
}

// Avoid repeated world copies in the web polyline renderer.
class _RunCrs extends Epsg3857 {
  const _RunCrs();
  @override
  bool get replicatesWorldLongitude => false;
}

class _RunningSessionMapState extends State<RunningSessionMap>
    with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final AnimationController _rotation =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 350),
      )..addListener(() {
        if (_ready && _follow) {
          _map.rotate(
            _rotationStart +
                _rotationDelta * Curves.easeOut.transform(_rotation.value),
          );
        }
      });
  double _rotationStart = 0, _rotationDelta = 0;
  Timer? _returnTimer;
  final _pointers = <int>{};
  bool _ready = false, _follow = true, _failed = false;
  int _attempt = 0;

  double get _targetRotation {
    final heading = widget.heading;
    return widget.northUp || heading == null || !heading.isFinite
        ? 0
        : (-heading) % 360;
  }

  void _applyCamera() {
    if (!_ready || !_follow) return;
    if (widget.position != null) _map.move(widget.position!, _map.camera.zoom);
    _rotation.stop();
    _rotationStart = _map.camera.rotation;
    // Cross north via the shortest turn (359° -> 1° is a 2° turn).
    _rotationDelta = (_targetRotation - _rotationStart + 540) % 360 - 180;
    if (_rotationDelta.abs() < .1) return;
    _rotation.forward(from: 0);
  }

  void _returnToRunner() {
    _returnTimer?.cancel();
    if (!mounted) return;
    setState(() => _follow = true);
    _applyCamera();
  }

  void _scheduleReturn() {
    _returnTimer?.cancel();
    if (_pointers.isEmpty && !_follow) {
      _returnTimer = Timer(const Duration(seconds: 5), _returnToRunner);
    }
  }

  void _explore() {
    _rotation.stop();
    if (_follow) setState(() => _follow = false);
    _scheduleReturn();
  }

  @override
  void didUpdateWidget(RunningSessionMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.northUp != oldWidget.northUp) {
      _returnTimer?.cancel();
      _follow = true;
    }
    if (_ready &&
        _follow &&
        (widget.position != oldWidget.position ||
            widget.heading != oldWidget.heading ||
            widget.northUp != oldWidget.northUp)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyCamera();
      });
    }
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    _rotation.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final segments = <int, List<LatLng>>{};
    for (final p in widget.points) {
      (segments[p.segment] ??= []).add(LatLng(p.latitude, p.longitude));
    }
    return Stack(
      children: [
        Listener(
          onPointerDown: (event) {
            _pointers.add(event.pointer);
            _returnTimer?.cancel();
          },
          onPointerUp: (event) {
            _pointers.remove(event.pointer);
            _scheduleReturn();
          },
          onPointerCancel: (event) {
            _pointers.remove(event.pointer);
            _scheduleReturn();
          },
          child: FlutterMap(
            key: const Key('running-live-map'),
            mapController: _map,
            options: MapOptions(
              crs: const _RunCrs(),
              initialCenter: widget.position ?? const LatLng(37.505, 126.957),
              initialZoom: 16,
              initialRotation: _targetRotation,
              minZoom: 3,
              maxZoom: 19,
              onMapReady: () => _ready = true,
              onPositionChanged: (_, gesture) {
                if (gesture) _explore();
              },
            ),
            children: [
              TileLayer(
                key: ValueKey(_attempt),
                tileProvider: widget.tileProvider,
                urlTemplate: mapTileUrl,
                maxNativeZoom: 19,
                userAgentPackageName: 'com.exerciseassist.team',
                tileBuilder: (context, tile, _) =>
                    ColorFiltered(colorFilter: softMapFilter, child: tile),
                errorTileCallback: (_, _, _) {
                  if (_failed) return;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !_failed) setState(() => _failed = true);
                  });
                },
              ),
              PolylineLayer(
                polylines: [
                  for (final segment in segments.values)
                    if (segment.length >= 2)
                      Polyline(
                        points: segment,
                        strokeWidth: 5,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ],
              ),
              if (widget.position != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: widget.position!,
                      width: 48,
                      height: 48,
                      child: Semantics(
                        label: widget.live ? '현재 위치' : '마지막 확인 위치',
                        child: Center(
                          child: Container(
                            key: const Key('running-location-dot'),
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.live
                                  ? const Color(0xFF1688FF)
                                  : Colors.blueGrey,
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x441688FF),
                                  blurRadius: 0,
                                  spreadRadius: 8,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (_failed)
          Positioned(
            top: 8,
            left: 12,
            right: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '지도 배경을 불러오지 못했어요. GPS 측정과 경로 기록은 계속 사용할 수 있어요.',
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _failed = false;
                        _attempt++;
                      }),
                      child: const Text('지도 재시도'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          right: 16,
          bottom: 100,
          child: StreamBuilder<MapEvent>(
            stream: _map.mapEventStream,
            builder: (context, snapshot) => Semantics(
              toggled: !widget.northUp,
              child: IconButton.filledTonal(
                key: const Key('running-compass'),
                tooltip: widget.northUp
                    ? '정북 고정 · 진행 방향으로 전환'
                    : '진행 방향 모드 · 정북 고정으로 전환',
                onPressed: widget.onToggleOrientation,
                icon: Transform.rotate(
                  angle:
                      (snapshot.data?.camera.rotation ??
                          (_ready ? _map.camera.rotation : 0)) *
                      math.pi /
                      180,
                  child: Icon(
                    Icons.explore,
                    color: widget.northUp
                        ? null
                        : Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 42,
          child: IconButton.filledTonal(
            key: const Key('running-recenter'),
            tooltip: '내 위치로 이동',
            onPressed: widget.locating
                ? null
                : () {
                    _returnToRunner();
                    widget.onLocate();
                  },
            icon: Icon(_follow ? Icons.my_location : Icons.location_searching),
          ),
        ),
        const Positioned(bottom: 0, left: 0, right: 0, child: MapAttribution()),
      ],
    );
  }
}
