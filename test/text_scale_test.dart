import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/features/focus/presentation/pages/pre_session_page.dart';
import 'package:focuslock/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';

void main() {
  testWidgets('PreSessionPage fits at 200% text scale', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appRepository = AppRepository(prefs);
    await appRepository.addBlockedApp(
      const BlockedApp(packageName: 'com.example.one', appName: 'One'),
    );
    await appRepository.addBlockedApp(
      const BlockedApp(packageName: 'com.example.two', appName: 'Two'),
    );
    final l10n = lookupAppLocalizations(const Locale('es'));
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider
            .overrideWith((ref) => SettingsRepository(prefs)),
        appRepositoryProvider.overrideWith((ref) => appRepository),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.darkTheme,
        home: const PreSessionPage(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(l10n.presessionDurationLabel),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('25 min'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text(l10n.presessionAppsToBlock),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.presessionAppsToBlock), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Onboarding permissions step fits at 200% text scale',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appRepository = AppRepository(prefs);
    final l10n = lookupAppLocalizations(const Locale('es'));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWith((ref) => appRepository),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.darkTheme,
        home: const OnboardingPage(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.onboardingButtonNext));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.onboardingButtonNext));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining(l10n.permissionsUsageStats, findRichText: true),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.textContaining(l10n.permissionsUsageStats, findRichText: true),
      findsOneWidget,
    );
  });
}
