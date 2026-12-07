import 'dart:async';

import 'package:web/web.dart' as web;

import 'network_probe.dart';

/// Web: the browser's own online flag and online/offline events
/// (Chrome DevTools "Offline" switches these too).
class _BrowserProbe implements NetworkProbe {
  @override
  Future<bool> isOnline() async => web.window.navigator.onLine;

  @override
  Stream<void> get changes => StreamGroupLite.merge([
    web.EventStreamProviders.onlineEvent.forTarget(web.window),
    web.EventStreamProviders.offlineEvent.forTarget(web.window),
  ]);
}

/// Tiny merge helper so we do not need package:async.
class StreamGroupLite {
  static Stream<void> merge(List<Stream<Object?>> streams) {
    late final StreamController<void> controller;
    final subs = <StreamSubscription<Object?>>[];
    controller = StreamController<void>.broadcast(
      onListen: () {
        for (final s in streams) {
          subs.add(s.listen((_) => controller.add(null)));
        }
      },
      onCancel: () {
        for (final s in subs) {
          s.cancel();
        }
        subs.clear();
      },
    );
    return controller.stream;
  }
}

NetworkProbe? createDeviceProbe() => _BrowserProbe();
