import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// 지도 그림(타일) 주소. 기본은 CARTO Voyager: 네이버지도처럼 밝고 깔끔한 색의 OpenStreetMap 지도.
/// (OSM 기본 그림으로 바꾸려면 --dart-define=RECRUITMENT_TILE_URL=https://tile.openstreetmap.org/{z}/{x}/{y}.png)
const mapTileUrl = String.fromEnvironment(
  'RECRUITMENT_TILE_URL',
  defaultValue: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
);

/// Keep catalogue/search controls usable when the tile network fails.
class ResilientTileLayer extends StatefulWidget {
  const ResilientTileLayer({super.key, this.url = mapTileUrl});
  final String url;
  @override
  State<ResilientTileLayer> createState() => _ResilientTileLayerState();
}

class _ResilientTileLayerState extends State<ResilientTileLayer> {
  bool failed = false;
  int attempt = 0;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      TileLayer(
        key: ValueKey(attempt),
        urlTemplate: widget.url,
        subdomains: const ['a', 'b', 'c', 'd'],
        // {r}: 고해상도 화면이면 @2x 그림을 받아 글씨가 선명하게 보인다
        retinaMode: widget.url.contains('{r}') && RetinaMode.isHighDensity(context),
        maxNativeZoom: 19,
        userAgentPackageName: 'com.exerciseassist.team',
        errorTileCallback: (_, error, stack) {
          if (failed) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !failed) setState(() => failed = true);
          });
        },
      ),
      if (failed)
        Positioned(
          left: 8,
          right: 8,
          bottom: 36,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '지도 이미지를 불러오지 못했어요. 장소 목록·검색은 계속 사용할 수 있어요.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      failed = false;
                      attempt++;
                    }),
                    child: const Text('재시도'),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
