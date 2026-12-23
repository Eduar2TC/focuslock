import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:focuslock/app/dependencies.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late SettingsRepository _settings;

  @override
  void initState() {
    super.initState();
    _settings = ref.read(settingsRepositoryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isStrict = ref.watch(enforcementLevelProvider) == 'strict';
    String minutes(int v) => l10n.presessionCustomMin(v);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(l10n.settingsAppbarTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        children: [
          _buildSection(
            l10n.settingsSectionFocus,
            [
              _DurationSetting(
                label: l10n.settingsFocusDuration,
                value: _settings.focusDuration,
                min: 5,
                max: 120,
                step: 5,
                format: minutes,
                onCommit: _settings.setFocusDuration,
              ),
              _DurationSetting(
                label: l10n.settingsShortBreak,
                value: _settings.shortBreak,
                min: 1,
                max: 30,
                format: minutes,
                onCommit: _settings.setShortBreak,
              ),
              _DurationSetting(
                label: l10n.settingsLongBreak,
                value: _settings.longBreak,
                min: 5,
                max: 60,
                step: 5,
                format: minutes,
                onCommit: _settings.setLongBreak,
              ),
              _DurationSetting(
                label: l10n.settingsCycles,
                value: _settings.cycles,
                min: 1,
                max: 10,
                format: (v) => '$v',
                onCommit: _settings.setCycles,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildSection(
            l10n.settingsSectionBlocking,
            [
              // Global mode selector (ADR-003): the mode is global and the
              // user must be able to see and change it here, not only in the
              // pre-session screen.
              _buildModeSelector(l10n),
              const SizedBox(height: 8),
              _buildSwitchSetting(
                l10n.settingsAllowBypassBlocking,
                _settings.allowEmergencyExit,
                (value) async {
                  await _settings.setAllowEmergencyExit(value);
                  if (mounted) setState(() {});
                },
                lockedByStrict: isStrict,
                strictNote: l10n.settingsStrictLocked,
              ),
              _buildSwitchSetting(
                l10n.settingsAllowCancelSession,
                _settings.allowCancelSession,
                (value) async {
                  await _settings.setAllowCancelSession(value);
                  if (mounted) setState(() {});
                },
                lockedByStrict: isStrict,
                strictNote: l10n.settingsStrictLocked,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildSection(
            l10n.settingsSectionNotifications,
            [
              _buildSwitchSetting(
                l10n.settingsSound,
                _settings.soundEnabled,
                (value) async {
                  await _settings.setSoundEnabled(value);
                  if (mounted) setState(() {});
                },
              ),
              _buildSwitchSetting(
                l10n.settingsVibration,
                _settings.vibrationEnabled,
                (value) async {
                  await _settings.setVibrationEnabled(value);
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildSection(
            l10n.settingsSectionData,
            [
              _buildActionSetting(
                l10n.settingsExportData,
                Icons.download_outlined,
                () => _exportData(l10n),
              ),
              _buildActionSetting(
                l10n.settingsDeleteHistory,
                Icons.delete_outline,
                () => _showDeleteConfirmation(l10n),
                isDestructive: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _exportData(AppLocalizations l10n) async {
    try {
      final sessionRepository = ref.read(focusSessionRepositoryProvider);
      final sessions = await sessionRepository.getAllSessions();

      final data = {
        'sessions': sessions
            .map((s) => {
                  'id': s.id,
                  'task': s.task,
                  'startedAt': s.startedAt.toIso8601String(),
                  'endedAt': s.endedAt?.toIso8601String(),
                  'plannedDuration': s.plannedDuration.inSeconds,
                  'actualDuration': s.actualDuration.inSeconds,
                  'status': s.status.name,
                  'cycles': s.cycles,
                  'completedCycles': s.completedCycles,
                  'interruptionCount': s.interruptionCount,
                  'blockedAttemptCount': s.blockedAttemptCount,
                  'score': s.score,
                })
            .toList(),
        'exportedAt': DateTime.now().toIso8601String(),
      };

      final jsonString = const JsonEncoder.withIndent('  ').convert(data);
      final directory = await getApplicationDocumentsDirectory();
      final file = File(
          '${directory.path}/focuslock_export_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(jsonString);

      if (!mounted) return;

      await Share.shareXFiles([XFile(file.path)],
          text: 'FocusLock Data Export');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsExportSuccess)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(l10n.settingsExportError),
            backgroundColor: AppTheme.errorColor),
      );
    }
  }

  void _showDeleteConfirmation(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surfaceColor,
        title: Text(l10n.settingsDeleteDialogTitle),
        content: Text(l10n.settingsDeleteDialogContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _deleteAllHistory(l10n);
            },
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.errorColor,
              backgroundColor: AppTheme.errorColor.withValues(alpha: 0.12),
              minimumSize: const Size(0, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAllHistory(AppLocalizations l10n) async {
    try {
      // Si hay una sesión activa, primero se cancela: si no, el bloqueo
      // quedaría armado con un sessionId que ya no existe en la DB
      // (REQ-BLK-41).
      final controller = ref.read(focusSessionControllerProvider.notifier);
      if (ref.read(focusSessionControllerProvider)?.session.isActive ?? false) {
        await controller.cancel();
      }
      final database = ref.read(databaseProvider);
      await database.delete(database.focusSessions).go();
      ref.read(sessionsRevisionProvider.notifier).state++;
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsDeleteSuccess)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(l10n.settingsDeleteError),
            backgroundColor: AppTheme.errorColor),
      );
    }
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.textSecondaryColor,
              ),
        ),
        const SizedBox(height: 12),
        // Material (not a colored Container) so ListTile ink and backgrounds
        // paint on it; otherwise Flutter asserts they would be invisible.
        Material(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }

  /// Selector de modo global (ADR-003). El cambio aplica a las próximas
  /// sesiones; una sesión en curso conserva el modo con el que arrancó.
  Widget _buildModeSelector(AppLocalizations l10n) {
    final current = ref.watch(enforcementLevelProvider);
    final isStrict = current == 'strict';
    final allowCancel = _settings.allowCancelSession;
    final standardDescription = allowCancel
        ? l10n.modeStandardDescription
        : l10n.modeStandardDescriptionNoCancel;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.presessionEnforcementMode,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(value: 'normal', label: Text(l10n.modeStandard)),
              ButtonSegment(value: 'strict', label: Text(l10n.modeStrict)),
            ],
            selected: {isStrict ? 'strict' : 'normal'},
            onSelectionChanged: (selection) async {
              final mode = selection.first;
              await _settings.setEnforcementLevel(mode);
              ref.read(enforcementLevelProvider.notifier).state = mode;
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 6),
          Text(
            isStrict ? l10n.modeStrictDescription : standardDescription,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.settingsModeAppliesNextSession,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  /// En modo estricto estos ajustes se ignoran en tiempo de ejecución, así
  /// que se muestran deshabilitados y con la explicación del modo.
  Widget _buildSwitchSetting(
    String label,
    bool value,
    Future<void> Function(bool) onChanged, {
    bool lockedByStrict = false,
    String? strictNote,
  }) {
    return SwitchListTile(
      title: Text(label),
      subtitle: lockedByStrict && strictNote != null
          ? Row(
              children: [
                const Icon(Icons.lock_outline,
                    size: 14, color: AppTheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strictNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            )
          : null,
      // In strict mode both options are off at runtime regardless of the
      // stored preference (REQ-BLK-17). Show the effective value; the stored
      // preference is untouched and comes back when switching to standard.
      value: lockedByStrict ? false : value,
      onChanged: lockedByStrict ? null : onChanged,
      // The theme paints the selected state green regardless of enabled, so a
      // locked switch looked active. Grey it out explicitly while locked.
      thumbColor: lockedByStrict
          ? WidgetStateProperty.all(AppTheme.onSurfaceVariant)
          : null,
      trackColor: lockedByStrict
          ? WidgetStateProperty.all(
              AppTheme.surfaceContainerHighest.withValues(alpha: 0.6))
          : null,
      activeThumbColor: lockedByStrict ? null : AppTheme.primaryColor,
    );
  }

  Widget _buildActionSetting(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: isDestructive ? AppTheme.errorColor : null,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: isDestructive ? AppTheme.errorColor : null,
        ),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }
}

/// Slider con valor local: mientras se arrastra solo cambia el estado de
/// este widget (sin escribir en SharedPreferences ni reconstruir la página).
/// El valor se persiste una sola vez, al soltar.
class _DurationSetting extends StatefulWidget {
  const _DurationSetting({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.format,
    required this.onCommit,
    this.step = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final String Function(int) format;
  final Future<void> Function(int) onCommit;

  @override
  State<_DurationSetting> createState() => _DurationSettingState();
}

class _DurationSettingState extends State<_DurationSetting> {
  late int _value;

  @override
  void initState() {
    super.initState();
    _value = _snap(widget.value);
  }

  int _snap(int v) {
    final clamped = v.clamp(widget.min, widget.max);
    return widget.min +
        ((clamped - widget.min) / widget.step).round() * widget.step;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  widget.format(_value),
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: AppTheme.primaryColor,
              inactiveTrackColor: AppTheme.surfaceContainerHighest,
              thumbColor: AppTheme.primaryColor,
              overlayColor: AppTheme.primaryColor.withValues(alpha: 0.12),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: _value.toDouble(),
              min: widget.min.toDouble(),
              max: widget.max.toDouble(),
              divisions: (widget.max - widget.min) ~/ widget.step,
              label: widget.format(_value),
              onChanged: (v) => setState(() => _value = _snap(v.round())),
              onChangeEnd: (_) => widget.onCommit(_value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Text(
                  widget.format(widget.min),
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  widget.format(widget.max),
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}