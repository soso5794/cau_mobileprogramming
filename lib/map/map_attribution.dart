import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../shared/app_mode.dart';
import 'resilient_tile_layer.dart';

/// Keep attribution visible, including at large text sizes, without a popup.
class MapAttribution extends StatelessWidget {
  const MapAttribution({
    super.key,
    this.alignment = Alignment.bottomRight,
    this.useSafeArea = true,
  });

  final AlignmentGeometry alignment;
  final bool useSafeArea;

  Future<void> _open(BuildContext context, String address) async {
    try {
      if (await launchUrl(Uri.parse(address))) return;
    } catch (_) {
      // Some desktop/device environments have no browser registered.
    }
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: AppText('출처 링크를 열지 못했어요. 브라우저 설정을 확인해주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: useSafeArea,
    bottom: useSafeArea,
    left: useSafeArea,
    right: useSafeArea,
    child: Align(
      alignment: alignment,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Wrap(
            spacing: 10,
            children: [
              InkWell(
                onTap: () =>
                    _open(context, 'https://www.openstreetmap.org/copyright'),
                child: const AppText(
                  '© OpenStreetMap contributors',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF616161),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              if (mapTileUrl.contains('cartocdn'))
                InkWell(
                  onTap: () => _open(context, 'https://carto.com/attributions'),
                  child: const AppText(
                    '© CARTO',
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF616161),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              if (useServer)
                InkWell(
                  onTap: () => _open(context, 'https://www.geoapify.com/'),
                  child: const AppText(
                    '검색: Geoapify',
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF616161),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
