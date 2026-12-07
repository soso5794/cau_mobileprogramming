/// Checks whether the device can reach the internet.
abstract interface class NetworkProbe {
  /// True when the internet looks reachable right now.
  Future<bool> isOnline();

  /// Fires when the platform reports a connectivity change (may never fire;
  /// [NetworkStatus] also checks on a timer and when the app resumes).
  Stream<void> get changes;
}
