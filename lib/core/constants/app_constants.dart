class AppConstants {
  AppConstants._();

  static const String appName = 'FocusLock';
  static const String appVersion = '1.0.0';

  static const int defaultFocusDuration = 25;
  static const int defaultShortBreak = 5;
  static const int defaultLongBreak = 15;
  static const int defaultCycles = 4;

  /// Long break every N completed focus cycles (REQ-LIFE-07). Documented
  /// business rule: the classic Pomodoro cadence.
  static const int longBreakEveryCycles = 4;

  static const int minFocusDuration = 5;
  static const int maxFocusDuration = 120;
  static const int minBreakDuration = 1;
  static const int maxBreakDuration = 60;

  /// Daily focus target used by the home dashboard "Today's Focus" card.
  static const int dailyFocusGoalMinutes = 150;

  static const String channelName = 'com.focuslock.app/native';
}
