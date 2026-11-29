import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Keep catalogue/search controls usable when the tile network fails.
class ResilientTileLayer extends StatefulWidget {
  const ResilientTileLayer({super.key, required this.url});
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
