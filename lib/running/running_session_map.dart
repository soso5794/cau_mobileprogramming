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
    required this.points,
    required this.live,
    required this.locating,
    required this.onLocate,
    this.tileProvider,
  });
  final LatLng? position;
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

class _RunningSessionMapState extends State<RunningSessionMap> {
  final _map = MapController();
  bool _ready = false, _follow = true, _failed = false;
  int _attempt = 0;

  @override
  void didUpdateWidget(RunningSessionMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready &&
        _follow &&
        widget.position != null &&
        widget.position != oldWidget.position) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _follow && widget.position != null) {
          _map.move(widget.position!, _map.camera.zoom);
        }
      });
    }
  }

  @override
  void dispose() {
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
        FlutterMap(
          key: const Key('running-live-map'),
          mapController: _map,
          options: MapOptions(
            crs: const _RunCrs(),
            initialCenter: widget.position ?? const LatLng(37.505, 126.957),
            initialZoom: 16,
            minZoom: 3,
            maxZoom: 19,
            onMapReady: () => _ready = true,
            onPositionChanged: (_, gesture) {
              if (gesture && _follow) setState(() => _follow = false);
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
          bottom: 42,
          child: IconButton.filledTonal(
            key: const Key('running-recenter'),
            tooltip: '내 위치로 이동',
            onPressed: widget.locating
                ? null
                : () {
                    setState(() => _follow = true);
                    if (_ready && widget.position != null) {
                      _map.move(widget.position!, _map.camera.zoom);
                    }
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
