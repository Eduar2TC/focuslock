class InstalledApp {
  final String packageName;
  final String appName;
  final String? icon;

  const InstalledApp({
    required this.packageName,
    required this.appName,
    this.icon,
  });

  factory InstalledApp.fromMap(Map<String, dynamic> map) {
    return InstalledApp(
      packageName: (map['packageName'] as String?) ?? '',
      appName: (map['appName'] as String?) ?? 'Unknown',
      icon: map['icon'] as String?,
    );
  }
}

class AppUsageEvent {
  final String packageName;
  final DateTime timestamp;

  const AppUsageEvent({
    required this.packageName,
    required this.timestamp,
  });
}

/// Effective blocking state reported by the native side (ADR-002).
class BlockingStatus {
  final bool armed;
  final bool serviceBound;

  /// Accessibility permission is enabled in system settings. This is the
  /// durable grant: the service binds asynchronously and re-arms from the
  /// persisted state, so blocking does not depend on being bound right now.
  final bool permissionEnabled;
  final List<String> packages;
  final bool allowEmergencyExit;
  final String? sessionId;
  final String? lastError;

  /// True when the native side could not be queried at all (bridge failure).
  /// It is NOT the same as "permission missing": the UI must say so
  /// (REQ-BLK-36).
  final bool unknownState;

  const BlockingStatus({
    required this.armed,
    required this.serviceBound,
    this.permissionEnabled = false,
    required this.packages,
    required this.allowEmergencyExit,
    this.sessionId,
    this.lastError,
    this.unknownState = false,
  });

  /// True when blocking is armed, the accessibility permission is granted and
  /// the service is actually connected. A not-yet-bound service cannot
  /// intercept, so the UI must not claim blocking until it is bound.
  bool get effective => armed && permissionEnabled && serviceBound;

  factory BlockingStatus.fromMap(Map<String, dynamic> map) {
    final rawPackages = map['packages'];
    return BlockingStatus(
      armed: map['armed'] as bool? ?? false,
      serviceBound: map['serviceBound'] as bool? ?? false,
      permissionEnabled: map['permissionEnabled'] as bool? ?? false,
      packages: rawPackages is List
          ? rawPackages.map((e) => e.toString()).toList()
          : const [],
      allowEmergencyExit: map['allowEmergencyExit'] as bool? ?? false,
      sessionId: map['sessionId'] as String?,
      lastError: map['lastError'] as String?,
    );
  }

  static const unknown = BlockingStatus(
    armed: false,
    serviceBound: false,
    permissionEnabled: false,
    packages: [],
    allowEmergencyExit: false,
    unknownState: true,
  );
}
