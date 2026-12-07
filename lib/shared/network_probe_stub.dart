import 'network_probe.dart';

/// Platforms without a probe are treated as always online.
NetworkProbe? createDeviceProbe() => null;
