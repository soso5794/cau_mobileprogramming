import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../shared/network_status.dart';

/// Shows a banner above every screen while the device is offline, and a short
/// "Back online" banner when the connection returns.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.status, required this.child});
  final NetworkStatus status;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: status,
    builder: (context, _) {
      final offline = !status.online;
      final back = status.online && status.justReconnected;
      final show = offline || back;
      return Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: show
                ? _Bar(
                    key: ValueKey(offline ? 'offline' : 'online'),
                    offline: offline,
                    onRetry: status.check,
                  )
                : const SizedBox(width: double.infinity),
          ),
          Expanded(
            // The banner already covers the status bar area.
            child: show
                ? MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: child,
                  )
                : child,
          ),
        ],
      );
    },
  );
}

class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.offline, required this.onRetry});
  final bool offline;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = offline ? const Color(0xFF2B2B2B) : const Color(0xFF15803D);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        key: Key(offline ? 'offline-banner' : 'online-banner'),
        color: color,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            child: Row(
              children: [
                Icon(
                  offline ? Icons.wifi_off_rounded : Icons.wifi_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  // At most 3 short lines, so the banner never pushes the
                  // screen away on small phones or with very large text.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        offline ? "You're offline" : 'Back online.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (offline)
                        const AppText(
                          'Saved data still works. AI, weather and maps need internet.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            height: 1.3,
                          ),
                        ),
                    ],
                  ),
                ),
                if (offline)
                  // No tooltip: the banner sits above the Navigator, where
                  // there is no Overlay for tooltips. Semantics keeps the
                  // label for screen readers.
                  Semantics(
                    button: true,
                    label: context.tr('Check connection again'),
                    excludeSemantics: true,
                    child: IconButton(
                      key: const Key('offline-banner-retry'),
                      color: Colors.white,
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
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
