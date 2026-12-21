import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/app/dependencies.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  List<_OnboardingStep> _steps = [];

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
            onPressed: () => context.push('/apps'),
          ),
        ],
      ),
      _OnboardingStep(
        title: l10n.onboardingStep5Title,
        subtitle: l10n.onboardingStep5Subtitle,
        icon: Icons.security_outlined,
        actions: [
          _StepAction(
            label: l10n.appsGrantUsageAccess,
            onPressed: () => _safe(
                () => ref.read(nativeFocusServiceProvider).openUsageSettings()),
          ),
          _StepAction(
            label: l10n.appsGrantAccessibilityAccess,
            onPressed: () => _safe(() => ref
                .read(nativeFocusServiceProvider)
                .openAccessibilitySettings()),
          ),
        ],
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
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<_StepAction> actions;
}