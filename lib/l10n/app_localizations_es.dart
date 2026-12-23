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
  String get commonDay => 'día';

  @override
  String get commonDays => 'días';

  @override
  String get homeTitle => 'Enfoque de hoy';

  @override
  String get homeStartButton => 'Iniciar enfoque';

  @override
  String get homeResumeSession => 'Reanudar sesión';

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
  String get presessionTaskLabel => '¿En qué estás trabajando?';

  @override
  String get presessionTaskHint =>
      'p. ej., escritura profunda, sprint de código...';

  @override
  String get presessionDurationLabel => 'Duración';

  @override
  String get presessionNoBlockedApps =>
      'Sin apps bloqueadas. Toca Gestionar para seleccionar apps.';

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
  String get focusExitDialogTitle => '¿Abandonar sesión?';

  @override
  String get focusExitDialogContent =>
      'Tu sesión de enfoque sigue en segundo plano. Puedes reanudarla desde la pantalla principal.';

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
  String get settingsShortBreak => 'Descanso corto';

  @override
  String get settingsLongBreak => 'Descanso largo';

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
  String get settingsExportError => 'No se pudieron exportar los datos.';

  @override
  String get settingsDeleteDialogTitle => 'Eliminar todo el historial';

  @override
  String get settingsDeleteDialogContent =>
      'Esto eliminará permanentemente todas tus sesiones de enfoque. Esta acción no se puede deshacer.';

  @override
  String get settingsDeleteSuccess => 'Historial eliminado correctamente';

  @override
  String get settingsDeleteError => 'No se pudo eliminar el historial.';

  @override
  String get statsAppbarTitle => 'Estadísticas';

  @override
  String get statsSessionsLabel => 'Sesiones';

  @override
  String get statsTotalFocusTimeLabel => 'Tiempo enfocado';

  @override
  String get statsCurrentStreakLabel => 'Racha actual';

  @override
  String get statsTodayLabel => 'Hoy';

  @override
  String get statsEmptyTodayTitle => 'Aún no hay sesiones completadas';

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
  String get permissionsCheckError => 'No se pudieron comprobar los permisos.';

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
      'Las notificaciones de FocusLock están desactivadas. No verás la notificación de estado de la sesión.';

  @override
  String get presessionErrorRequiresApps =>
      'Añade al menos una app que bloquear antes de comenzar.';

  @override
  String get sessionActionError =>
      'No se pudo completar la acción. Inténtalo de nuevo.';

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
  String get appsErrorDescription => 'No se pudieron cargar las apps.';

  @override
  String get statsErrorDescription => 'No se pudieron cargar las estadísticas.';

  @override
  String get notificationSessionActiveTitle => 'Sesión de enfoque activa';

  @override
  String notificationSessionRecoveringBody(String task, int minutes) {
    return '$task - $minutes minutos restantes';
  }

  @override
  String get navHome => 'Inicio';

  @override
  String get commonClear => 'Limpiar';

  @override
  String get commonRetry => 'Reintentar';

  @override
  String get homeScheduleReady => 'Listo para tu próxima sesión de enfoque.';

  @override
  String get homeScheduleActive => 'Tienes una sesión de enfoque en curso.';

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
  String get presessionReadyTitle => '¿Listo para enfocar?';

  @override
  String get presessionReadySubtitle =>
      'Define tu intención y bloquea las distracciones.';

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
  String get modeStandardDescriptionNoCancel =>
      'No puedes terminar la sesión antes de tiempo. El bloqueo puede tener salida de emergencia si la activas.';

  @override
  String get modeStrict => 'Estricto';

  @override
  String get modeStrictDescription =>
      'Sin botón de cancelar y sin saltar el bloqueo. La sesión corre hasta el final.';

  @override
  String get settingsModeAppliesNextSession =>
      'Aplica a las próximas sesiones. Una sesión en curso conserva el modo con el que arrancó.';

  @override
  String get settingsStrictLocked => 'Desactivado en modo estricto';

  @override
  String get modeRecommended => 'Recomendado';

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
  String get focusSheetConfirm => 'Terminar sesión';

  @override
  String get blockedDefaultTask => 'Tu sesión de enfoque';

  @override
  String get blockedStayFocused => 'Mantente enfocado.';

  @override
  String get blockedBreathe =>
      'Respira. Tu yo del futuro te agradecerá terminar esta sesión.';

  @override
  String get blockedYouChose => 'Elegiste enfocarte en';

  @override
  String blockedTimeRemaining(String time) {
    return '$time restantes';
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
