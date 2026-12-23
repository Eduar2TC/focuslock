// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get app_name => 'FocusLock';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get timeAM => 'AM';

  @override
  String get timePM => 'PM';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonDay => 'day';

  @override
  String get commonDays => 'days';

  @override
  String get homeTitle => 'Today\'s focus';

  @override
  String get homeStartButton => 'Start focus';

  @override
  String get homeResumeSession => 'Resume session';

  @override
  String get onboardingStep1Title => 'Welcome to FocusLock';

  @override
  String get onboardingStep1Subtitle =>
      'A tool for deep work, not another distraction.';

  @override
  String get onboardingStep4Title => 'Choose your distractions';

  @override
  String get onboardingStep4Subtitle =>
      'Select the apps that pull you away from your work.';

  @override
  String get onboardingStep5Title => 'Grant permissions';

  @override
  String get onboardingStep5Subtitle =>
      'FocusLock needs these to protect your focus time.';

  @override
  String get onboardingStep6Title => 'You\'re ready';

  @override
  String get onboardingStep6Subtitle =>
      'Put your phone down and start working. We will handle the rest.';

  @override
  String get onboardingButtonNext => 'Next';

  @override
  String get onboardingButtonStart => 'Get started';

  @override
  String get onboardingButtonSkip => 'Skip for now';

  @override
  String get onboardingPermissionsOptionalNote =>
      'You can skip this now. Strict mode will ask for these permissions before it starts a session.';

  @override
  String get presessionTaskLabel => 'What are you working on?';

  @override
  String get presessionTaskHint => 'e.g., deep writing, coding sprint...';

  @override
  String get presessionDurationLabel => 'Duration';

  @override
  String get presessionNoBlockedApps =>
      'No apps blocked. Tap Manage to select apps.';

  @override
  String get presessionStartButton => 'Start focus';

  @override
  String focusCycleIndicator(int current, int total) {
    return 'Cycle $current of $total';
  }

  @override
  String get focusBreakTitle => 'Break';

  @override
  String get focusSkipBreak => 'Skip break';

  @override
  String get focusResume => 'Resume focus';

  @override
  String get focusPause => 'Pause session';

  @override
  String get focusExitDialogTitle => 'Leave session?';

  @override
  String get focusExitDialogContent =>
      'Your focus session keeps running in the background. You can resume it from the home screen.';

  @override
  String get focusExitDialogStay => 'Keep focusing';

  @override
  String get focusExitDialogExit => 'Exit to home';

  @override
  String get completionTitleCompleted => 'Session complete';

  @override
  String get completionTitleCancelled => 'Session ended';

  @override
  String get completionInfoTask => 'Task';

  @override
  String get completionInfoScore => 'Focus score';

  @override
  String get completionInfoCurrentStreak => 'Current streak';

  @override
  String get completionEncourage => 'Nice work! Every focused minute counts.';

  @override
  String get completionDoneButton => 'Done';

  @override
  String get settingsAppbarTitle => 'Settings';

  @override
  String get settingsSectionFocus => 'Focus';

  @override
  String get settingsFocusDuration => 'Focus duration';

  @override
  String get settingsShortBreak => 'Short break';

  @override
  String get settingsLongBreak => 'Long break';

  @override
  String get settingsCycles => 'Cycles';

  @override
  String get settingsSectionBlocking => 'Blocking';

  @override
  String get settingsAllowBypassBlocking => 'Allow bypass blocking';

  @override
  String get settingsAllowCancelSession => 'Allow cancel session';

  @override
  String get settingsSectionNotifications => 'Notifications';

  @override
  String get settingsSound => 'Sound';

  @override
  String get settingsVibration => 'Vibration';

  @override
  String get settingsSectionData => 'Data';

  @override
  String get settingsExportData => 'Export data';

  @override
  String get settingsDeleteHistory => 'Delete history';

  @override
  String get settingsExportSuccess => 'Data exported successfully';

  @override
  String get settingsExportError => 'Could not export data.';

  @override
  String get settingsDeleteDialogTitle => 'Delete all history';

  @override
  String get settingsDeleteDialogContent =>
      'This will permanently delete all your focus sessions. This action cannot be undone.';

  @override
  String get settingsDeleteSuccess => 'History deleted successfully';

  @override
  String get settingsDeleteError => 'Could not delete history.';

  @override
  String get statsAppbarTitle => 'Statistics';

  @override
  String get statsSessionsLabel => 'Sessions';

  @override
  String get statsTotalFocusTimeLabel => 'Focus time';

  @override
  String get statsCurrentStreakLabel => 'Current streak';

  @override
  String get statsTodayLabel => 'Today';

  @override
  String get statsEmptyTodayTitle => 'No completed sessions yet';

  @override
  String get statsEmptyTodayDescription =>
      'Start a focus session to see your progress here.';

  @override
  String get statsEmptyTodayCta => 'Start focus';

  @override
  String get statsSubtitle => 'Focus metrics & digital wellbeing';

  @override
  String get statsPeriodWeek => 'Week';

  @override
  String get statsPeriodMonth => 'Month';

  @override
  String statsDeltaToday(String delta) {
    return '$delta vs yesterday';
  }

  @override
  String statsDeltaWeek(String delta) {
    return '$delta vs last week';
  }

  @override
  String statsDeltaMonth(String delta) {
    return '$delta vs last month';
  }

  @override
  String statsDailyAvg(String value) {
    return 'Daily avg: $value';
  }

  @override
  String statsCompletionRate(int percent) {
    return '$percent% completion rate';
  }

  @override
  String statsPausesUsed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cancelled sessions',
      one: '$count cancelled session',
    );
    return '$_temp0';
  }

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String statsBestStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Best: $count days',
      one: 'Best: $count day',
    );
    return '$_temp0';
  }

  @override
  String get statsFocusChartTitle => 'Focus time (hours)';

  @override
  String statsDailyTarget(String target) {
    return 'Daily target: $target';
  }

  @override
  String statsTodayChip(String value) {
    return 'Today: $value';
  }

  @override
  String statsPeriodTotal(String value) {
    return 'Total: $value';
  }

  @override
  String statsWeeklyTotal(String value) {
    return 'Weekly total: $value';
  }

  @override
  String statsOnTrack(String goal) {
    return 'On track for $goal goal';
  }

  @override
  String get statsInterventionsTitle => 'Interventions';

  @override
  String get statsInterventionsSubtitle =>
      'Distractions prevented by FocusLock during sessions';

  @override
  String get statsQualityTitle => 'Focus quality & pattern';

  @override
  String get statsInsightChip => 'Insight';

  @override
  String statsPeakWindow(String start, String end) {
    return 'Peak focus window: $start – $end';
  }

  @override
  String statsInsightBody(int percent) {
    return 'You complete $percent% of sessions started before noon.';
  }

  @override
  String get statsConsistencyTitle => 'Consistency score';

  @override
  String statsConsistencyValue(int score) {
    return '$score / 100';
  }

  @override
  String get appsAppbarTitle => 'Blocked apps';

  @override
  String get appsPermissionsRequired => 'Permissions required';

  @override
  String get appsGrantUsageAccess => 'Grant usage access';

  @override
  String get appsGrantAccessibilityAccess => 'Grant accessibility access';

  @override
  String get permissionsPageTitle => 'Permissions required';

  @override
  String get permissionsPageSubtitle =>
      'A strict session blocks other apps. FocusLock needs these permissions to work.';

  @override
  String get permissionsCheckError => 'Could not check permissions.';

  @override
  String get permissionsUsageStats => 'Usage access';

  @override
  String get permissionsAccessibility => 'Accessibility access';

  @override
  String get permissionsGranted => 'Granted';

  @override
  String get permissionsMissing => 'Missing';

  @override
  String get permissionsAllGranted => 'All permissions granted';

  @override
  String get permissionsContinue => 'Continue';

  @override
  String get permissionsNotConnected => 'Not connected';

  @override
  String get permissionsReconnect => 'Reconnect';

  @override
  String get permissionsRetry => 'Retry';

  @override
  String get permissionsNotConnectedHint =>
      'Accessibility is enabled but the service is not connected. Open accessibility settings, turn FocusLock off and on, then retry.';

  @override
  String get notificationsDisabledHint =>
      'Notifications are turned off for FocusLock. You will not see the session status notification.';

  @override
  String get presessionErrorRequiresApps =>
      'Add at least one app to block before starting.';

  @override
  String get sessionActionError => 'Could not complete the action. Try again.';

  @override
  String get presessionStandardNoBlockingTitle => 'Start without blocking?';

  @override
  String get presessionStandardNoBlockingBody =>
      'FocusLock does not have the permissions it needs to block apps. The session will run, but apps will not be blocked.';

  @override
  String get presessionStandardNoBlockingContinue => 'Start anyway';

  @override
  String get appsEmptyTitle => 'No apps found';

  @override
  String get appsErrorDescription => 'Could not load apps.';

  @override
  String get statsErrorDescription => 'Could not load statistics.';

  @override
  String get notificationSessionActiveTitle => 'Focus session active';

  @override
  String notificationSessionRecoveringBody(String task, int minutes) {
    return '$task - $minutes minutes remaining';
  }

  @override
  String get navHome => 'Home';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonRetry => 'Retry';

  @override
  String get homeScheduleReady => 'Ready for your next focus session.';

  @override
  String get homeScheduleActive => 'You have a focus session in progress.';

  @override
  String homeSessionsCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions completed',
      one: '$count session completed',
    );
    return '$_temp0';
  }

  @override
  String homeGoalPercent(int percent) {
    return '$percent% goal';
  }

  @override
  String homeStreakLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days streak',
      one: '$count day streak',
    );
    return '$_temp0';
  }

  @override
  String homeBestStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Best: $count days',
      one: 'Best: 1 day',
    );
    return '$_temp0';
  }

  @override
  String get homeRecentActivity => 'Recent activity';

  @override
  String get homeViewAll => 'View all';

  @override
  String get homeRecentEmpty =>
      'No sessions yet. Start your first focus session.';

  @override
  String get homeRecentCompleted => 'Completed';

  @override
  String get homeRecentCancelled => 'Cancelled';

  @override
  String get presessionReadyTitle => 'Ready to focus?';

  @override
  String get presessionReadySubtitle =>
      'Set your intention and lock away distractions.';

  @override
  String get presessionCustom => 'Custom';

  @override
  String get presessionCustomDuration => 'Custom duration';

  @override
  String get presessionCustomSet => 'Set duration';

  @override
  String presessionCustomMin(int min) {
    return '$min min';
  }

  @override
  String get presessionMin => 'min';

  @override
  String get presessionAppsToBlock => 'Apps to block';

  @override
  String presessionActiveCount(int count) {
    return '$count active';
  }

  @override
  String get presessionManage => 'Manage';

  @override
  String presessionMoreCount(int count) {
    return '+$count more';
  }

  @override
  String get presessionEnforcementMode => 'Enforcement mode';

  @override
  String get modeStandard => 'Standard';

  @override
  String get modeStandardDescription =>
      'You can end the session early if you need to. Early exits are saved as cancelled.';

  @override
  String get modeStandardDescriptionNoCancel =>
      'You cannot end the session early. Blocking can have an emergency exit if you enable it.';

  @override
  String get modeStrict => 'Strict';

  @override
  String get modeStrictDescription =>
      'No cancel button and no bypass. The session runs until the end.';

  @override
  String get settingsModeAppliesNextSession =>
      'Applies to the next sessions. A session already running keeps the mode it started with.';

  @override
  String get settingsStrictLocked => 'Disabled in strict mode';

  @override
  String get modeRecommended => 'Recommended';

  @override
  String get focusModeStrict => 'STRICT FOCUS';

  @override
  String get focusModeStandard => 'STANDARD FOCUS';

  @override
  String get focusBreakTime => 'BREAK TIME';

  @override
  String get focusRestrictedMode => 'RESTRICTED MODE';

  @override
  String get focusPausedLabel => 'PAUSED';

  @override
  String focusLockedDownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Phone is locked down • $count apps blocked',
      one: 'Phone is locked down • $count app blocked',
    );
    return '$_temp0';
  }

  @override
  String get focusBlockingInactive => 'Blocking inactive';

  @override
  String focusBlockingInactiveReason(String reason) {
    return 'Blocking inactive: $reason';
  }

  @override
  String get focusBlockingReasonPermission =>
      'accessibility permission missing';

  @override
  String get focusBlockingReasonService => 'service not connected';

  @override
  String get focusBlockingReasonError => 'native error';

  @override
  String get focusBlockingReasonUnknown => 'could not check the blocking state';

  @override
  String get focusBlockingNoApps => 'Blocking inactive: no apps selected';

  @override
  String get focusBlockingWithExit => 'Blocking with exit allowed';

  @override
  String get focusPauseDisabledStrict => 'Strict mode does not allow pausing';

  @override
  String get focusEndSessionEarly => 'End session early';

  @override
  String get focusSheetTitle => 'Break focus session?';

  @override
  String get focusSheetBody =>
      'This session will be saved as cancelled and won\'t count toward your streak.';

  @override
  String get focusSheetConfirm => 'End session';

  @override
  String get blockedDefaultTask => 'Your focus session';

  @override
  String get blockedStayFocused => 'Stay focused.';

  @override
  String get blockedBreathe =>
      'Breathe. Your future self will thank you for finishing this session.';

  @override
  String get blockedYouChose => 'You chose to focus on';

  @override
  String blockedTimeRemaining(String time) {
    return '$time remaining';
  }

  @override
  String blockedAppIsLocked(String app) {
    return '$app is locked';
  }

  @override
  String get blockedStrictActive => 'Strict mode is active';

  @override
  String get blockedStrictWarning =>
      'Strict mode is on: this session can\'t be ended early. Head back to your timer.';

  @override
  String get blockedReturnToFocus => 'Return to focus';

  @override
  String get blockedEndSessionAnyway => 'End session anyway';

  @override
  String get blockedUrges => 'Urges peak and fade within 3 minutes';

  @override
  String get blockedBreakStreak => 'Break your streak?';

  @override
  String get blockedBreath =>
      'You are only minutes away from locking in today\'s best focus session. Take three slow breaths instead.';

  @override
  String get blockedKeepGoing => 'I will keep going';

  @override
  String get blockedQuitSession => 'Quit session';

  @override
  String presessionSessionTotal(int cycles, int min) {
    String _temp0 = intl.Intl.pluralLogic(
      cycles,
      locale: localeName,
      other: '$cycles cycles of $min min',
      one: '1 cycle of $min min',
    );
    return '$_temp0';
  }
}
