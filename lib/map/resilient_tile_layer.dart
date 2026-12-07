import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// 지도 그림(타일) 주소. 기본은 API 키가 필요 없는 OpenStreetMap 표준 지도.
/// 다른 지도 그림을 쓰려면 --dart-define=RECRUITMENT_TILE_URL=... (키가 필요한 서비스는 약관 확인)
const mapTileUrl = String.fromEnvironment(
  'RECRUITMENT_TILE_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

/// 네이버지도처럼 밝고 차분한 느낌을 내는 색 보정.
/// 채도를 60%로 낮추고(원색 → 파스텔), 전체를 살짝 밝게 만든다. (5×4 색 행렬: R, G, B, A 순)
const softMapFilter = ColorFilter.matrix(<double>[
  0.6165, 0.2575, 0.0260, 0, 24, //
  0.0765, 0.7975, 0.0260, 0, 24, //
  0.0765, 0.2575, 0.5660, 0, 24, //
  0, 0, 0, 1, 0,
]);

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
        // 지도 그림 한 장 한 장에 색 보정을 씌운다 (마커·글씨에는 영향 없음)
        tileBuilder: (context, tile, _) =>
            ColorFiltered(colorFilter: softMapFilter, child: tile),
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
                    child: AppText(
                      '지도 이미지를 불러오지 못했어요. 장소 목록·검색은 계속 사용할 수 있어요.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      failed = false;
                      attempt++;
                    }),
                    child: const AppText('재시도'),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
