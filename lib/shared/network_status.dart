import 'dart:async';

import 'package:flutter/widgets.dart';

import 'network_probe.dart';
import 'network_probe_stub.dart'
    if (dart.library.io) 'network_probe_io.dart'
    if (dart.library.js_interop) 'network_probe_web.dart';

export 'network_probe.dart';

/// App-wide internet status for the offline banner.
///
/// Checks when the platform reports a change, when the app comes back to the
/// foreground, and on a timer (more often while offline).
class NetworkStatus extends ChangeNotifier with WidgetsBindingObserver {
  /// Without a probe (tests, previews) the app is always treated as online.
  NetworkStatus({
    NetworkProbe? probe,
    this.onlineInterval = const Duration(seconds: 10),
    this.offlineInterval = const Duration(seconds: 4),
  }) : _probe = probe {
    if (probe == null) return;
    WidgetsBinding.instance.addObserver(this);
    _changes = probe.changes.listen((_) => check());
    check();
  }

  /// The real device check used by the app (socket test or browser flag).
  factory NetworkStatus.device() => NetworkStatus(probe: createDeviceProbe());

  final NetworkProbe? _probe;
  final Duration onlineInterval, offlineInterval;
  StreamSubscription<void>? _changes;
  Timer? _timer, _reconnectTimer;
  bool _online = true, _justReconnected = false, _checking = false;
  bool _disposed = false;

  bool get online => _online;

  /// True for a few seconds after the connection comes back.
  bool get justReconnected => _justReconnected;

  Future<void> check() async {
    final probe = _probe;
    if (probe == null || _checking || _disposed) return;
    _checking = true;
    bool now;
    try {
      now = await probe.isOnline();
    } catch (_) {
      now = false;
    }
    _checking = false;
    if (_disposed) return;
    _schedule(now);
    if (now == _online) return;
    _online = now;
    _reconnectTimer?.cancel();
    _justReconnected = now;
    if (now) {
      _reconnectTimer = Timer(const Duration(seconds: 3), () {
        _justReconnected = false;
        if (!_disposed) notifyListeners();
      });
    }
    notifyListeners();
  }

  void _schedule(bool online) {
    _timer?.cancel();
    _timer = Timer(online ? onlineInterval : offlineInterval, check);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _reconnectTimer?.cancel();
    _changes?.cancel();
    if (_probe != null) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
