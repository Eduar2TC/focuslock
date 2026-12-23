// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get app_name => 'FocusLock';

  @override
  String get greetingMorning => 'Buenos días';

  @override
  String get greetingAfternoon => 'Buenas tardes';

  @override
  String get greetingEvening => 'Buenas noches';

  @override
  String get timeAM => 'a. m.';

  @override
  String get timePM => 'p. m.';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonError => 'Error';

  @override
  String get commonDay => 'día';

  @override
  String get commonDays => 'días';

  @override
  String get commonCycles => 'ciclos';

  @override
  String get homeTitle => 'Enfoque de hoy';

  @override
  String get homeStartButton => 'Iniciar enfoque';

  @override
  String get homeResumeSession => 'Reanudar sesión';

  @override
  String get homeActiveSession => 'Sesión de enfoque en curso';

  @override
  String get homeStatsButton => 'Estadísticas';

  @override
  String get homeSettingsButton => 'Ajustes';

  @override
  String get homeStatFocusTimeLabel => 'Tiempo enfocado';

  @override
  String get homeStatStreakLabel => 'Racha';

  @override
  String get onboardingStep1Title => 'Bienvenido a FocusLock';

  @override
  String get onboardingStep1Subtitle =>
      'Una herramienta para trabajo profundo, no otra distracción.';

  @override
  String get onboardingStep4Title => 'Elige tus distracciones';

  @override
  String get onboardingStep4Subtitle =>
      'Selecciona las apps que te alejan de tu trabajo.';

  @override
  String get onboardingStep5Title => 'Concede permisos';

  @override
  String get onboardingStep5Subtitle =>
      'FocusLock los necesita para proteger tu tiempo de enfoque.';

  @override
  String get onboardingStep6Title => 'Estás listo';

  @override
  String get onboardingStep6Subtitle =>
      'Deja tu teléfono y empieza a trabajar. Nosotros nos encargamos del resto.';

  @override
  String get onboardingButtonNext => 'Siguiente';

  @override
  String get onboardingButtonStart => 'Empezar';

  @override
  String get onboardingButtonSkip => 'Omitir por ahora';

  @override
  String get onboardingPermissionsOptionalNote =>
      'Puedes omitir esto ahora. El modo estricto te pedirá estos permisos antes de iniciar una sesión.';

  @override
  String get presessionAppbarTitle => 'Nueva sesión';

  @override
  String get presessionTaskLabel => '¿En qué estás trabajando?';

  @override
  String get presessionTaskHint =>
      'p. ej., Escritura profunda, Sprint de código...';

  @override
  String get presessionDurationLabel => 'Duración';

  @override
  String presessionDurationSummary(int duration) {
    return 'Se usarán $duration minutos a menos que elijas otra opción';
  }

  @override
  String get presessionBlockedAppsLabel => 'Apps bloqueadas';

  @override
  String get presessionNoBlockedApps =>
      'Sin apps bloqueadas. Toca Editar para seleccionar apps.';

  @override
  String get presessionErrorEmptyTask => 'Por favor, ingresa una tarea.';

  @override
  String get presessionStartButton => 'Iniciar enfoque';

  @override
  String focusCycleIndicator(int current, int total) {
    return 'Ciclo $current de $total';
  }

  @override
  String get focusBreakTitle => 'Descanso';

  @override
  String get focusSkipBreak => 'Saltar descanso';

  @override
  String get focusResume => 'Reanudar enfoque';

  @override
  String get focusPause => 'Pausar sesión';

  @override
  String get focusCancelDialogTitle => '¿Cancelar sesión?';

  @override
  String get focusCancelDialogContent =>
      'Tu progreso se guardará, pero la sesión se marcará como cancelada.';

  @override
  String get focusCancelDialogKeepGoing => 'Seguir enfocado';

  @override
  String get focusCancelDialogConfirm => 'Cancelar sesión';

  @override
  String get focusExitDialogTitle => '¿Abandonar sesión?';

  @override
  String get focusExitDialogContent =>
      'Tu sesión de enfoque sigue en segundo plano. Puedes reanudarla desde la pantalla principal o la notificación.';

  @override
  String get focusExitDialogStay => 'Seguir enfocado';

  @override
  String get focusExitDialogExit => 'Salir al Inicio';

  @override
  String get completionTitleCompleted => 'Sesión completada';

  @override
  String get completionTitleCancelled => 'Sesión terminada';

  @override
  String get completionInfoTask => 'Tarea';

  @override
  String get completionInfoScore => 'Puntuación';

  @override
  String get completionInfoCurrentStreak => 'Racha actual';

  @override
  String get completionEncourage =>
      '¡Buen trabajo! Cada minuto de enfoque cuenta.';

  @override
  String get completionDoneButton => 'Listo';

  @override
  String get settingsAppbarTitle => 'Ajustes';

  @override
  String get settingsSectionFocus => 'Enfoque';

  @override
  String get settingsFocusDuration => 'Duración de enfoque';

  @override
  String get settingsShortBreak => 'Descanso Corto';

  @override
  String get settingsLongBreak => 'Descanso Largo';

  @override
  String get settingsCycles => 'Ciclos';

  @override
  String get settingsSectionBlocking => 'Bloqueo';

  @override
  String get settingsAllowBypassBlocking => 'Permitir saltar bloqueo';

  @override
  String get settingsAllowCancelSession => 'Permitir cancelar sesión';

  @override
  String get settingsSectionNotifications => 'Notificaciones';

  @override
  String get settingsSound => 'Sonido';

  @override
  String get settingsVibration => 'Vibración';

  @override
  String get settingsSectionData => 'Datos';

  @override
  String get settingsExportData => 'Exportar datos';

  @override
  String get settingsDeleteHistory => 'Eliminar historial';

  @override
  String get settingsExportSuccess => 'Datos exportados correctamente';

  @override
  String settingsExportError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get settingsDeleteDialogTitle => 'Eliminar Todo el Historial';

  @override
  String get settingsDeleteDialogContent =>
      'Esto eliminará permanentemente todas tus sesiones de enfoque. Esta acción no se puede deshacer.';

  @override
  String get settingsDeleteSuccess => 'Historial eliminado correctamente';

  @override
  String settingsDeleteError(String error) {
    return 'Error al eliminar: $error';
  }

  @override
  String get statsAppbarTitle => 'Estadísticas';

  @override
  String get statsOverviewSection => 'Resumen';

  @override
  String get statsSessionsLabel => 'Sesiones';

  @override
  String statsSessionsValue(int count) {
    return '$count completadas';
  }

  @override
  String get statsSessionsDone => 'Hecho';

  @override
  String get statsTotalFocusTimeLabel => 'Tiempo enfocado';

  @override
  String get statsCurrentStreakLabel => 'Racha actual';

  @override
  String statsCurrentStreakValue(int count) {
    return '$count días';
  }

  @override
  String get statsTodayLabel => 'Hoy';

  @override
  String statsTodayWithCount(int count) {
    return 'Hoy ($count sesiones)';
  }

  @override
  String get statsEmptyTodayTitle => 'Sin sesiones en los últimos 30 días';

  @override
  String get statsEmptyTodayDescription =>
      'Inicia una sesión de enfoque para ver tu progreso aquí.';

  @override
  String get statsEmptyTodayCta => 'Iniciar enfoque';

  @override
  String get statsSubtitle => 'Métricas de enfoque y bienestar digital';

  @override
  String get statsPeriodWeek => 'Semana';

  @override
  String get statsPeriodMonth => 'Mes';

  @override
  String statsDeltaToday(String delta) {
    return '$delta vs ayer';
  }

  @override
  String statsDeltaWeek(String delta) {
    return '$delta vs la semana pasada';
  }

  @override
  String statsDeltaMonth(String delta) {
    return '$delta vs el mes pasado';
  }

  @override
  String statsDailyAvg(String value) {
    return 'Promedio diario: $value';
  }

  @override
  String statsCompletionRate(int percent) {
    return '$percent% tasa de finalización';
  }

  @override
  String get statsSuccessRateLabel => 'Tasa de éxito';

  @override
  String get statsSuccessRateSubtitle => 'Modo estricto intacto';

  @override
  String statsPausesUsed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sesiones canceladas',
      one: '$count sesión cancelada',
    );
    return '$_temp0';
  }

  @override
  String statsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días',
      one: 'día',
    );
    return '$_temp0';
  }

  @override
  String statsBestStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mejor: $count días',
      one: 'Mejor: $count día',
    );
    return '$_temp0';
  }

  @override
  String get statsFocusChartTitle => 'Tiempo enfocado (horas)';

  @override
  String statsDailyTarget(String target) {
    return 'Meta diaria: $target';
  }

  @override
  String statsTodayChip(String value) {
    return 'Hoy: $value';
  }

  @override
  String statsPeriodTotal(String value) {
    return 'Total: $value';
  }

  @override
  String statsWeeklyTotal(String value) {
    return 'Total semanal: $value';
  }

  @override
  String statsOnTrack(String goal) {
    return 'En camino a la meta de $goal';
  }

  @override
  String get statsInterventionsTitle => 'Intervenciones';

  @override
  String get statsInterventionsSubtitle =>
      'Distracciones evitadas por FocusLock durante las sesiones';

  @override
  String statsInterventionsTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count en total',
      one: '1 en total',
    );
    return '$_temp0';
  }

  @override
  String get statsAppBlocking => 'Bloqueando';

  @override
  String get statsBlockedAppsEmpty => 'Aún no se bloquean apps.';

  @override
  String get statsQualityTitle => 'Calidad y patrón de enfoque';

  @override
  String get statsInsightChip => 'Dato clave';

  @override
  String statsPeakWindow(String start, String end) {
    return 'Franja de mayor enfoque: $start – $end';
  }

  @override
  String statsInsightBody(int percent) {
    return 'Completas el $percent% de las sesiones iniciadas antes del mediodía.';
  }

  @override
  String get statsConsistencyTitle => 'Puntuación de constancia';

  @override
  String statsConsistencyValue(int score) {
    return '$score / 100';
  }

  @override
  String get appsAppbarTitle => 'Apps bloqueadas';

  @override
  String get appsPermissionsRequired => 'Permisos requeridos';

  @override
  String get appsGrantUsageAccess => 'Conceder acceso de uso';

  @override
  String get appsGrantAccessibilityAccess => 'Conceder acceso de accesibilidad';

  @override
  String get permissionsPageTitle => 'Permisos requeridos';

  @override
  String get permissionsPageSubtitle =>
      'Una sesión estricta bloquea otras apps. FocusLock necesita estos permisos para funcionar.';

  @override
  String get permissionsUsageStats => 'Acceso de uso';

  @override
  String get permissionsAccessibility => 'Acceso de accesibilidad';

  @override
  String get permissionsGranted => 'Concedido';

  @override
  String get permissionsMissing => 'Faltante';

  @override
  String get permissionsAllGranted => 'Todos los permisos concedidos';

  @override
  String get permissionsContinue => 'Continuar';

  @override
  String get permissionsNotConnected => 'No conectado';

  @override
  String get permissionsReconnect => 'Reconectar';

  @override
  String get permissionsRetry => 'Reintentar';

  @override
  String get permissionsNotConnectedHint =>
      'La accesibilidad está activada pero el servicio no está conectado. Abre los ajustes de accesibilidad, desactiva y vuelve a activar FocusLock, y reintenta.';

  @override
  String get notificationsDisabledHint =>
      'Las notificaciones de FocusLock están desactivadas. La sesión sigue bloqueando apps, pero no verás la notificación de estado.';

  @override
  String get presessionErrorRequiresApps =>
      'Añade al menos una app que bloquear antes de comenzar.';

  @override
  String get presessionStandardNoBlockingTitle => '¿Iniciar sin bloqueo?';

  @override
  String get presessionStandardNoBlockingBody =>
      'FocusLock no tiene los permisos necesarios para bloquear apps. La sesión correrá, pero las apps no se bloquearán.';

  @override
  String get presessionStandardNoBlockingContinue => 'Iniciar de todos modos';

  @override
  String get appsEmptyTitle => 'No se encontraron apps';

  @override
  String appsErrorLoad(String error) {
    return 'Error al cargar apps: $error';
  }

  @override
  String statsErrorLoad(String error) {
    return 'Error al cargar estadísticas: $error';
  }

  @override
  String get notificationSessionActiveTitle => 'Sesión de enfoque activa';

  @override
  String notificationSessionActiveBody(String task, int minutes) {
    return '$task - $minutes minutos';
  }

  @override
  String notificationSessionRecoveringBody(String task, int minutes) {
    return '$task - $minutes minutos restantes';
  }

  @override
  String get achievementFirstSessionTitle => 'Primer paso';

  @override
  String get achievementFirstSessionDescription =>
      'Completa tu primera sesión de enfoque';

  @override
  String get achievementStreak3Title => 'Constante';

  @override
  String get achievementStreak3Description => 'Mantén una racha de 3 días';

  @override
  String get achievementStreak7Title => 'Dedicado';

  @override
  String get achievementStreak7Description => 'Mantén una racha de 7 días';

  @override
  String get achievementSessions10Title => 'Enfocado';

  @override
  String get achievementSessions10Description =>
      'Completa 10 sesiones de enfoque';

  @override
  String get achievementSessions50Title => 'Disciplinado';

  @override
  String get achievementSessions50Description =>
      'Completa 50 sesiones de enfoque';

  @override
  String get achievementFocus10hTitle => 'Trabajador profundo';

  @override
  String get achievementFocus10hDescription =>
      'Acumula 10 horas de tiempo de enfoque';

  @override
  String get navHome => 'Inicio';

  @override
  String get commonClear => 'Limpiar';

  @override
  String get homeCalmMind => 'Mente en calma';

  @override
  String get homeScheduleReady => 'Listo para tu próxima sesión de enfoque.';

  @override
  String homeSessionsCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sesiones completadas',
      one: '$count sesión completada',
    );
    return '$_temp0';
  }

  @override
  String homeGoalPercent(int percent) {
    return '$percent% de la meta';
  }

  @override
  String homeStreakLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días de racha',
      one: '$count día de racha',
    );
    return '$_temp0';
  }

  @override
  String homeBestStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Récord: $count días',
      one: 'Récord: 1 día',
    );
    return '$_temp0';
  }

  @override
  String get homeStreakActive => 'Activo';

  @override
  String get homeRecentActivity => 'Actividad reciente';

  @override
  String get homeViewAll => 'Ver todo';

  @override
  String get homeRecentEmpty =>
      'Aún no hay sesiones. Inicia tu primera sesión de enfoque.';

  @override
  String get homeRecentCompleted => 'Completada';

  @override
  String get homeRecentCancelled => 'Cancelada';

  @override
  String get presessionSetupChip => 'Configuración de Sesión';

  @override
  String get presessionReadyTitle => '¿Listo para enfocar?';

  @override
  String get presessionReadySubtitle =>
      'Define tu intención y bloquea las distracciones.';

  @override
  String get presessionRequired => 'Obligatorio';

  @override
  String get presessionTaskDefault => 'Construir mi aplicación Flutter';

  @override
  String get presessionCustom => 'Personalizado';

  @override
  String get presessionCustomDuration => 'Duración personalizada';

  @override
  String get presessionCustomSet => 'Establecer duración';

  @override
  String presessionCustomMin(int min) {
    return '$min min';
  }

  @override
  String get presessionMin => 'min';

  @override
  String get presessionAppsToBlock => 'Apps a bloquear';

  @override
  String presessionActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count activas',
      one: '1 activa',
    );
    return '$_temp0';
  }

  @override
  String get presessionManage => 'Gestionar';

  @override
  String presessionMoreCount(int count) {
    return '+$count más';
  }

  @override
  String get presessionEnforcementMode => 'Modo de cumplimiento';

  @override
  String get modeStandard => 'Estándar';

  @override
  String get modeStandardDescription =>
      'Puedes terminar la sesión antes de tiempo si lo necesitas. Las salidas anticipadas se guardan como canceladas.';

  @override
  String get modeStrict => 'Estricto';

  @override
  String get modeStrictDescription =>
      'Sin botón de cancelar y sin saltar el bloqueo. La sesión corre hasta el final.';

  @override
  String get settingsModeAppliesNextSession =>
      'Aplica a las próximas sesiones. Una sesión en curso conserva el modo con el que arrancó.';

  @override
  String get modeRecommended => 'Recomendado';

  @override
  String presessionStartWithDuration(int min) {
    return 'Iniciar Enfoque ($min min)';
  }

  @override
  String get presessionFaceDownTip =>
      'Poner tu teléfono boca abajo atenuará automáticamente la pantalla.';

  @override
  String get focusModeStrict => 'ENFOQUE ESTRICTO';

  @override
  String get focusModeStandard => 'ENFOQUE ESTÁNDAR';

  @override
  String get focusBreakTime => 'TIEMPO DE DESCANSO';

  @override
  String get focusRestrictedMode => 'MODO RESTRINGIDO';

  @override
  String get focusPausedLabel => 'PAUSADO';

  @override
  String get focusNoAppsBlocked => 'Sin apps bloqueadas';

  @override
  String focusLockedDownCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Teléfono bloqueado • $count apps bloqueadas',
      one: 'Teléfono bloqueado • $count app bloqueada',
    );
    return '$_temp0';
  }

  @override
  String get focusZenPill => 'Deja el teléfono y sumérgete.';

  @override
  String get focusBlockingInactive => 'Bloqueo inactivo';

  @override
  String focusBlockingInactiveReason(String reason) {
    return 'Bloqueo inactivo: $reason';
  }

  @override
  String get focusBlockingReasonPermission => 'falta permiso de accesibilidad';

  @override
  String get focusBlockingReasonService => 'servicio no conectado';

  @override
  String get focusBlockingReasonError => 'error nativo';

  @override
  String get focusBlockingReasonUnknown =>
      'no se pudo consultar el estado del bloqueo';

  @override
  String get focusBlockingNoApps =>
      'Bloqueo inactivo: no hay apps seleccionadas';

  @override
  String get focusBlockingWithExit => 'Bloqueo con salida permitida';

  @override
  String get focusPauseDisabledStrict => 'El modo estricto no permite pausar';

  @override
  String get focusEndSessionEarly => 'Terminar sesión antes de tiempo';

  @override
  String get focusSheetTitle => '¿Romper sesión de enfoque?';

  @override
  String get focusSheetBody =>
      'Esta sesión se guardará como cancelada y no contará para tu racha.';

  @override
  String get focusUnlockPhone => 'Desbloquear teléfono';

  @override
  String get focusSheetConfirm => 'Terminar sesión';

  @override
  String get blockedDefaultTask => 'Tu sesión de enfoque';

  @override
  String get blockedFallbackApp => 'Esta app';

  @override
  String get blockedInterventionGate => 'Puerta de intervención';

  @override
  String get blockedStayFocused => 'Mantente enfocado.';

  @override
  String get blockedBreathe =>
      'Respira. Tu yo del futuro te agradecerá terminar esta sesión.';

  @override
  String get blockedYouChose => 'Elegiste enfocarte en';

  @override
  String get blockedDeepWork => 'Trabajo profundo';

  @override
  String blockedTimeRemaining(String time) {
    return '$time restantes';
  }

  @override
  String blockedSessionTarget(int minutes) {
    return 'Objetivo de sesión: ${minutes}m';
  }

  @override
  String blockedAppIsLocked(String app) {
    return '$app está bloqueada';
  }

  @override
  String get blockedStrictActive => 'El modo estricto está activo';

  @override
  String get blockedStrictWarning =>
      'El modo estricto está activo: esta sesión no se puede terminar antes de tiempo. Vuelve a tu temporizador.';

  @override
  String get blockedReturnToFocus => 'Volver al enfoque';

  @override
  String get blockedEndSessionAnyway => 'Terminar sesión de todos modos';

  @override
  String get blockedUrges =>
      'Los impulsos alcanzan su punto máximo y desaparecen en 3 minutos';

  @override
  String get blockedBreakStreak => '¿Romper tu racha?';

  @override
  String get blockedBreath =>
      'Estás a solo minutos de asegurar la mejor sesión de enfoque de hoy. Respira lenta y profundamente tres veces en su lugar.';

  @override
  String get blockedKeepGoing => 'Voy a continuar';

  @override
  String get blockedQuitSession => 'Abandonar sesión';

  @override
  String presessionSessionTotal(int cycles, int min) {
    String _temp0 = intl.Intl.pluralLogic(
      cycles,
      locale: localeName,
      other: '$cycles ciclos de $min min',
      one: '1 ciclo de $min min',
    );
    return '$_temp0';
  }
}
