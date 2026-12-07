import 'dart:async';
import 'dart:io';

import 'network_probe.dart';

/// Android / iOS / desktop: try to open a TCP connection to well-known public
/// servers (no DNS lookup, so cached DNS cannot hide a dead connection).
class _SocketProbe implements NetworkProbe {
  static const _targets = [('1.1.1.1', 443), ('8.8.8.8', 53)];

  @override
  Future<bool> isOnline() async {
    for (final (host, port) in _targets) {
      try {
        final socket = await Socket.connect(
          host,
          port,
          timeout: const Duration(seconds: 3),
        );
        socket.destroy();
        return true;
      } catch (_) {
        // try the next target
      }
    }
    return false;
  }

  @override
  Stream<void> get changes => const Stream.empty();
}

NetworkProbe? createDeviceProbe() => _SocketProbe();
