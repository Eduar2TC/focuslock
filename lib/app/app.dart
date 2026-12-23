import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/l10n/l10n_access.dart';
import 'package:focuslock/app/router.dart';
import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/shared/theme/app_theme.dart';

class FocusLockApp extends ConsumerWidget {
  const FocusLockApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    // Global observer: whenever a session completes (from any screen) go to
    // the completion page. El refresco de datos (streak, dashboard,
    // estadísticas) lo dispara el controller vía sessionsRevisionProvider
    // una vez que la sesión ya está guardada en la BD.
    ref.listen(focusSessionControllerProvider, (previous, next) {
      if (next != null &&
          next.session.isCompleted &&
          previous?.session.isCompleted != true) {
        router.go('/completion');
      }
    });

    // Intercepción desde cualquier ruta (incluido /home): el servicio nativo
    // avisa por el canal y la UI abre la página de intervención
    // (REQ-BLK-34).
    ref.listen<AsyncValue<int>>(blockedInterceptionProvider, (previous, next) {
      next.whenData((_) {
        final state = ref.read(focusSessionControllerProvider);
        if (state != null && state.session.isActive) {
          router.go('/blocked-app');
        }
      });
    });
    return MaterialApp.router(
      title: 'FocusLock',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
      builder: (context, child) {
        activeAppLocalizations.value = AppLocalizations.of(context)!;
        return child!;
      },
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('es'),
      ],
    );
  }
}