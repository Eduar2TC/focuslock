import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/motion/motion.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';

class PreSessionPage extends ConsumerStatefulWidget {
  const PreSessionPage({super.key});

  @override
  ConsumerState<PreSessionPage> createState() => _PreSessionPageState();
}

class _PreSessionPageState extends ConsumerState<PreSessionPage> {
  static const int _maxVisibleChips = 5;

  final TextEditingController _taskController = TextEditingController();
  late int _selectedDuration;
  late String _selectedMode;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsRepositoryProvider);
    _selectedDuration = settings.focusDuration;
    _selectedMode = settings.enforcementLevel == 'strict' ? 'strict' : 'normal';
  }

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  List<int> get _durationOptions {
    final options = <int>[15, 25, 45, 60];
    if (!options.contains(_selectedDuration)) {
      options.add(_selectedDuration);
    }
    options.sort();
    return options;
  }

  List<BlockedApp> get _enabledBlockedApps {
    final repository = ref.read(appRepositoryProvider);
    return repository.getBlockedApps().where((app) => app.enabled).toList();
  }

  /// Vuelve a construir la página al regresar de Gestionar para que el
  /// contador y los chips reflejen los cambios guardados.
  Future<void> _openBlockedApps() async {
    await context.push('/apps');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            _buildHeader(l10n),
            const SizedBox(height: 24),
            _buildTaskInput(l10n),
            const SizedBox(height: 24),
            _buildDurationSelector(l10n),
            const SizedBox(height: 24),
            _buildBlockedAppsSection(l10n),
            const SizedBox(height: 24),
            _buildEnforcementMode(l10n),
          ],
        ),
      ),
      // Scaffold keeps bottomNavigationBar behind the keyboard (only the body
      // is resized), so lift the start bar by the IME inset.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: _buildStartBar(l10n),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.presessionReadyTitle,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.presessionReadySubtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildTaskInput(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.presessionTaskLabel,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Icon(Icons.edit_note, size: 22, color: AppTheme.primaryColor),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _taskController,
                  style: const TextStyle(fontSize: 16, color: AppTheme.onSurface),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: l10n.presessionTaskHint,
                    hintStyle: const TextStyle(color: AppTheme.onSurfaceVariant),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _taskController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox(width: 14);
                  return IconButton(
                    onPressed: _taskController.clear,
                    icon: const Icon(Icons.close,
                        size: 18, color: AppTheme.onSurfaceVariant),
                    tooltip: l10n.commonClear,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDurationSelector(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              l10n.presessionDurationLabel,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
            ),
            TextButton(
              onPressed: () => _showCustomDurationSheet(l10n),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 40),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      l10n.presessionCustom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.tune, size: 14),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: _durationOptions.map((minutes) {
            final isSelected = _selectedDuration == minutes;
            void select() =>
                setState(() => _selectedDuration = minutes);
            return Expanded(
              child: Semantics(
                button: true,
                selected: isSelected,
                label: '$minutes ${l10n.presessionMin}',
                excludeSemantics: true,
                onTap: select,
                child: PressableScale(
                  onTap: select,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.primaryContainer
                          : AppTheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '$minutes',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 20,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected
                                ? AppTheme.onPrimaryContainer
                                : AppTheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.presessionMin,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppTheme.onPrimaryContainer
                                : AppTheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _showCustomDurationSheet(AppLocalizations l10n) async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppTheme.surfaceContainerHigh,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) =>
          _CustomDurationSheet(initialMinutes: _selectedDuration),
    );
    if (minutes != null && mounted) {
      setState(() => _selectedDuration = minutes);
    }
  }

  Widget _buildBlockedAppsSection(AppLocalizations l10n) {
    final apps = _enabledBlockedApps;
    final visible = apps.take(_maxVisibleChips).toList();
    final extra = apps.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    l10n.presessionAppsToBlock,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      l10n.presessionActiveCount(apps.length),
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _openBlockedApps,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 40),
              ),
              icon: const Icon(Icons.edit, size: 15),
              label: Text(l10n.presessionManage),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (apps.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              l10n.presessionNoBlockedApps,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...visible.map((app) => _AppBlockChip(app: app)),
              if (extra > 0)
                Semantics(
                  button: true,
                  label: l10n.presessionMoreCount(extra),
                  excludeSemantics: true,
                  onTap: _openBlockedApps,
                  child: PressableScale(
                    onTap: _openBlockedApps,
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.cardColor,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            l10n.presessionMoreCount(extra),
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              color: AppTheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildEnforcementMode(AppLocalizations l10n) {
    final settings = ref.read(settingsRepositoryProvider);
    final standardDescription = settings.allowCancelSession
        ? l10n.modeStandardDescription
        : l10n.modeStandardDescriptionNoCancel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            l10n.presessionEnforcementMode,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
          ),
        ),
        const SizedBox(height: 12),
        _ModeCard(
          title: l10n.modeStandard,
          icon: Icons.lock_open_rounded,
          description: standardDescription,
          selected: _selectedMode == 'normal',
          recommended: false,
          onTap: () => _selectMode('normal'),
        ),
        const SizedBox(height: 10),
        _ModeCard(
          title: l10n.modeStrict,
          icon: Icons.shield_rounded,
          description: l10n.modeStrictDescription,
          selected: _selectedMode == 'strict',
          recommended: true,
          onTap: () => _selectMode('strict'),
        ),
        const SizedBox(height: 8),
        // El modo es global (ADR-003): cambiarlo aquí lo cambia para las
        // próximas sesiones, no solo para esta.
        Text(
          l10n.settingsModeAppliesNextSession,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }

  void _selectMode(String mode) {
    if (_selectedMode == mode) return;
    setState(() => _selectedMode = mode);
    ref.read(settingsRepositoryProvider).setEnforcementLevel(mode);
    ref.read(enforcementLevelProvider.notifier).state = mode;
  }

  /// Total real de la sesión (ciclos × minutos) y botón de inicio, fijos
  /// abajo. El botón se habilita solo cuando hay una tarea escrita.
  Widget _buildStartBar(AppLocalizations l10n) {
    final cycles = ref.read(settingsRepositoryProvider).cycles;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.presessionSessionTotal(cycles, _selectedDuration),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _taskController,
          builder: (context, value, _) {
            final canStart = value.text.trim().isNotEmpty;
            return SizedBox(
              width: double.infinity,
              height: 56,
              child: PressableScale(
                enabled: canStart,
                onTap: canStart ? _startSession : null,
                child: FilledButton.icon(
                  onPressed: canStart ? _startSession : null,
                  icon: const Icon(Icons.bolt, size: 22),
                  label: Text(l10n.presessionStartButton),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: AppTheme.onPrimaryColor,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  void _startSession() async {
    final task = _taskController.text.trim();
    if (task.isEmpty) return;
    if (ref.read(focusSessionControllerProvider)?.session.isActive ?? false) {
      context.go('/focus');
      return;
    }
    if (_selectedMode == 'strict') {
      if (_enabledBlockedApps.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.presessionErrorRequiresApps),
          ),
        );
        return;
      }
      if (!await _hasBlockingPermissions()) {
        if (!mounted) return;
        context.push('/permissions');
        return;
      }
    } else {
      // En estándar se puede iniciar sin permisos, pero el usuario debe
      // saberlo antes de arrancar, no descubrirlo con el temporizador
      // corriendo (REQ-PERM-03).
      if (!await _hasBlockingPermissions()) {
        if (!mounted) return;
        final proceed = await _confirmStandardWithoutBlocking();
        if (proceed != true || !mounted) return;
      }
    }

    try {
      final controller = ref.read(focusSessionControllerProvider.notifier);
      controller.prepareSession(task, durationMinutes: _selectedDuration);
      // Un intento de la sesión anterior no puede aparecer en la nueva
      // (REQ-BLK-35).
      ref.read(blockedAppAttemptProvider.notifier).state = null;
      if (!mounted) return;
      context.push('/focus');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.sessionActionError),
        ),
      );
    }
  }

  /// A strict session must actually block apps. The durable requirement is
  /// that the accessibility permission is granted in system settings and the
  /// usage-access permission is granted. The service binds asynchronously and
  /// re-arms from the persisted state, so waiting for it to be connected is
  /// not required and only adds friction.
  Future<bool> _hasBlockingPermissions() async {
    try {
      final result =
          await ref.read(nativeFocusServiceProvider).hasRequiredPermissions();
      final accessibilityEnabled = result['accessibility'] ?? false;
      final usage = result['usageStats'] ?? false;
      return accessibilityEnabled && usage;
    } catch (_) {
      // Fail closed: if the bridge cannot confirm permissions we must not
      // start a strict session that claims to block (ADR-005).
      return false;
    }
  }

  /// En estándar se puede iniciar sin bloqueo, pero el usuario debe
  /// confirmarlo antes de arrancar (REQ-PERM-03).
  Future<bool?> _confirmStandardWithoutBlocking() {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.presessionStandardNoBlockingTitle),
        content: Text(l10n.presessionStandardNoBlockingBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.presessionStandardNoBlockingContinue),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.icon,
    required this.description,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final String description;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semanticsLabel = recommended
        ? '$title. $description. ${l10n.modeRecommended}'
        : '$title. $description';
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.surfaceContainerHighest
                : AppTheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(
                    color: AppTheme.primaryColor.withValues(alpha: 0.4),
                    width: 1)
                : null,
          ),
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primaryColor
                      : AppTheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(Icons.circle, size: 8, color: AppTheme.onPrimaryColor)
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (recommended)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            l10n.modeRecommended,
                            style: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        )
                      else
                        Icon(icon, size: 18, color: AppTheme.onSurfaceVariant),
                    ],
                  ),
                  const SizedBox(height: 6),
                    Text(
                      description,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppBlockChip extends StatelessWidget {
  const _AppBlockChip({required this.app});

  final BlockedApp app;

  @override
  Widget build(BuildContext context) {
    final monogram = app.appName.isNotEmpty
        ? app.appName.substring(0, 1).toUpperCase()
        : app.packageName.substring(0, 1).toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              monogram,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            app.appName,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CustomDurationSheet extends StatefulWidget {
  const _CustomDurationSheet({required this.initialMinutes});

  /// Duración actualmente elegida en la pantalla de pre-sesión.
  final int initialMinutes;

  @override
  State<_CustomDurationSheet> createState() => _CustomDurationSheetState();
}

class _CustomDurationSheetState extends State<_CustomDurationSheet> {
  static const int _min = 5;
  static const int _max = 120;
  static const int _step = 5;

  late int _minutes;

  @override
  void initState() {
    super.initState();
    final clamped = widget.initialMinutes.clamp(_min, _max);
    _minutes = _min + ((clamped - _min) / _step).round() * _step;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    const divisions = (_max - _min) ~/ _step;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.onSurfaceVariant.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(9999),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.presessionCustomDuration,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.presessionCustomMin(_minutes),
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 40,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryColor,
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: AppTheme.primaryColor,
              inactiveTrackColor: AppTheme.surfaceContainerHighest,
              thumbColor: AppTheme.primaryColor,
              overlayColor: AppTheme.primaryColor.withValues(alpha: 0.12),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              valueIndicatorColor: AppTheme.primaryColor,
            ),
            child: Slider(
              value: _minutes.toDouble(),
              min: _min.toDouble(),
              max: _max.toDouble(),
              divisions: divisions,
              label: l10n.presessionCustomMin(_minutes),
              onChanged: (v) => setState(() => _minutes = v.round()),
            ),
          ),
          Row(
            children: [
              Text(
                l10n.presessionCustomMin(_min),
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                l10n.presessionCustomMin(_max),
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _minutes),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: AppTheme.onPrimaryColor,
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.presessionCustomSet),
            ),
          ),
        ],
      ),
    );
  }
}