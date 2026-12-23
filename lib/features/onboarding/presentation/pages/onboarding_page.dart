import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  List<_OnboardingStep> _steps = [];

  /// Live permission state shown on the permissions step. Onboarding may be
  /// skipped (best practice: never trap the user behind a system settings
  /// flow), but the step must be honest about what is still missing.
  Map<String, bool> _permissions = const {};

  /// Blocked apps chosen so far, shown on the distractions step so the user
  /// can see what they picked when they come back from the apps screen.
  List<BlockedApp> _blockedApps = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
    _refreshBlockedApps();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check after the user returns from the system settings screens or
    // from the apps screen.
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
      _refreshBlockedApps();
    }
  }

  void _refreshBlockedApps() {
    final apps = ref
        .read(appRepositoryProvider)
        .getBlockedApps()
        .where((a) => a.enabled)
        .toList();
    if (mounted) setState(() => _blockedApps = apps);
  }

  Future<void> _refreshPermissions() async {
    try {
      final result =
          await ref.read(nativeFocusServiceProvider).hasRequiredPermissions();
      if (mounted) setState(() => _permissions = result);
    } catch (_) {
      // Non-Android environment: leave the status unknown.
    }
  }

  bool get _hasUsage => _permissions['usageStats'] ?? false;
  bool get _hasAccessibility => _permissions['accessibility'] ?? false;
  bool get _hasAccessibilityRunning =>
      _permissions['accessibilityRunning'] ?? false;

  /// Enabled in settings but the service is not bound: Android shows the
  /// service as not working and blocking cannot happen until it reconnects.
  bool get _accessibilityNotConnected =>
      _hasAccessibility && !_hasAccessibilityRunning;

  bool get _allPermissionsGranted =>
      _hasUsage && _hasAccessibility && _hasAccessibilityRunning;

  /// 4 pasos (antes 6): los pasos de "elegir apps" y "permisos" ahora
  /// permiten hacerlo ahí mismo en vez de solo describirlo.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context)!;
    _steps = [
      _OnboardingStep(
        title: l10n.onboardingStep1Title,
        subtitle: l10n.onboardingStep1Subtitle,
        icon: Icons.lock_outline,
      ),
      _OnboardingStep(
        title: l10n.onboardingStep4Title,
        subtitle: l10n.onboardingStep4Subtitle,
        icon: Icons.block_outlined,
        actions: [
          _StepAction(
            label: l10n.presessionManage,
            onPressed: () async {
              // `from=onboarding` hides the permission banner on the apps
              // screen: the next onboarding step asks for them once.
              await context.push('/apps?from=onboarding');
              // Returning from the apps screen does not fire the app lifecycle
              // callback, so refresh the summary explicitly.
              _refreshBlockedApps();
            },
          ),
        ],
        showBlockedApps: true,
      ),
      _OnboardingStep(
        title: l10n.onboardingStep5Title,
        subtitle: l10n.onboardingStep5Subtitle,
        icon: Icons.security_outlined,
        showPermissions: true,
      ),
      _OnboardingStep(
        title: l10n.onboardingStep6Title,
        subtitle: l10n.onboardingStep6Subtitle,
        icon: Icons.check_circle_outline,
      ),
    ];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  /// Fuera de Android (desktop/tests) los canales nativos no existen.
  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  void _nextPage() {
    if (_currentPage < _steps.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  Future<void> _completeOnboarding() async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool('hasCompletedOnboarding', true);

    if (mounted) {
      context.go('/home');
    }
  }

  /// Live state of the two permissions the strict mode needs. Onboarding can
  /// be skipped, but the user must see what is still missing and that strict
  /// mode will ask for it again on the first strict session.
  Widget _buildPermissionStatus(AppLocalizations l10n) {
    Widget row(String label, bool granted, {bool notConnected = false}) {
      final color = granted && !notConnected
          ? AppTheme.successColor
          : AppTheme.warningColor;
      final status = !granted
          ? l10n.permissionsMissing
          : (notConnected
              ? l10n.permissionsNotConnected
              : l10n.permissionsGranted);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              granted && !notConnected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              size: 16,
              color: color,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$label: ',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    TextSpan(
                      text: status,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        row(l10n.permissionsUsageStats, _hasUsage),
        if (!_hasUsage)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: OutlinedButton(
              onPressed: () => _safe(() => ref
                  .read(nativeFocusServiceProvider)
                  .openUsageSettings()),
              child: Text(l10n.appsGrantUsageAccess),
            ),
          ),
        row(
          l10n.permissionsAccessibility,
          _hasAccessibility,
          notConnected: _accessibilityNotConnected,
        ),
        if (!_hasAccessibility)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: OutlinedButton(
              onPressed: () => _safe(() => ref
                  .read(nativeFocusServiceProvider)
                  .openAccessibilitySettings()),
              child: Text(l10n.appsGrantAccessibilityAccess),
            ),
          ),
        if (_accessibilityNotConnected) ...[
          const SizedBox(height: 8),
          Text(
            l10n.permissionsNotConnectedHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.warningColor,
                ),
          ),
          OutlinedButton(
            onPressed: () => _safe(() => ref
                .read(nativeFocusServiceProvider)
                .openAccessibilitySettings()),
            child: Text(l10n.permissionsReconnect),
          ),
        ],
        if (!_allPermissionsGranted) ...[
          const SizedBox(height: 8),
          Text(
            l10n.onboardingPermissionsOptionalNote,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.textSecondaryColor,
                ),
          ),
        ],
      ],
    );
  }

  /// Shows the apps the user already picked on the distractions step, so
  /// coming back from the apps screen does not look like nothing was chosen.
  Widget _buildBlockedAppsSummary(AppLocalizations l10n) {
    if (_blockedApps.isEmpty) {
      return Text(
        l10n.presessionNoBlockedApps,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textSecondaryColor,
            ),
      );
    }
    final names = _blockedApps.take(5).map((a) => a.appName).join(', ');
    final extra = _blockedApps.length - 5;
    final summary = extra > 0 ? '$names +$extra' : names;
    return Column(
      children: [
        Text(
          l10n.presessionActiveCount(_blockedApps.length),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          summary,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _steps.length,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  final step = _steps[index];
                  // Scroll por si el texto del sistema es grande o la
                  // pantalla es baja.
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            step.icon,
                            size: 80,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(height: 40),
                          Text(
                            step.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            step.subtitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(color: AppTheme.textSecondaryColor),
                          ),
                          if (step.actions.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            for (final action in step.actions)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: OutlinedButton(
                                  onPressed: action.onPressed,
                                  child: Text(action.label),
                                ),
                              ),
                          ],
                          if (step.showPermissions) ...[
                            const SizedBox(height: 12),
                            _buildPermissionStatus(l10n),
                          ],
                          if (step.showBlockedApps) ...[
                            const SizedBox(height: 12),
                            _buildBlockedAppsSummary(l10n),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _steps.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: _currentPage == index ? 20 : 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9999),
                          color: _currentPage == index
                              ? AppTheme.primaryColor
                              : AppTheme.dividerColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _nextPage,
                    child: Text(
                      _currentPage == _steps.length - 1
                          ? l10n.onboardingButtonStart
                          : l10n.onboardingButtonNext,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _completeOnboarding,
                    child: Text(l10n.onboardingButtonSkip),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepAction {
  const _StepAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;
}

class _OnboardingStep {
  const _OnboardingStep({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
    this.showPermissions = false,
    this.showBlockedApps = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<_StepAction> actions;

  /// Renders the live granted/missing state for each permission.
  final bool showPermissions;

  /// Renders the apps already chosen as distractions.
  final bool showBlockedApps;
}