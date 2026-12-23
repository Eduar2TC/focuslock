# FocusLock

Sistema de enforcement de concentración para Android.

FocusLock no es un temporizador Pomodoro. Es un sistema que ayuda al usuario a abandonar físicamente el teléfono durante sesiones de trabajo enfocado.

**INTENTION + ENFORCEMENT + FEEDBACK**

## Características principales

- Sesiones Pomodoro configurables (5-120 minutos)
- Bloqueo de aplicaciones distractoras mediante Accessibility Service
- Persistencia local-first (sin backend)
- Score de rendimiento y streaks
- Dark mode
- UI extremadamente minimalista durante sesiones

## Requisitos

- Flutter 3.27+
- Android SDK 24+ (Android 7.0)
- Java 17

## Instalación

```bash
cd focuslock
flutter pub get
flutter build apk
```

## Arquitectura

Clean Architecture + Feature-first organization:

```
lib/
├── app/                    # App config, routing, DI
├── core/                   # Constants, errors, services, utils
├── features/
│   ├── onboarding/         # Welcome flow
│   ├── focus/              # Session domain + UI
│   ├── apps/               # Blocked apps management
│   ├── settings/           # App configuration
│   ├── statistics/         # Progress tracking
│   └── achievements/       # Milestones
└── shared/                 # Theme, widgets
```

Each feature follows:

```
feature/
├── data/       # datasources, models, repositories
├── domain/     # entities, repositories, usecases
└── presentation/  # pages, widgets, controllers
```

## Stack tecnológico

| Capa | Tecnología |
|------|-----------|
| UI | Flutter + Material 3 |
| State | Riverpod |
| Routing | GoRouter |
| Database | Drift (SQLite) |
| Preferences | SharedPreferences |
| Android | Kotlin + MethodChannel |

## Motor Pomodoro

El temporizador usa `endTimestamp` como fuente de verdad del tiempo restante; el `Timer.periodic(1s)` solo dispara el tick y el cálculo. Esto garantiza precisión después de que Android suspende la app.

```dart
remaining = endTimestamp - DateTime.now()
```

Ver `specs/session-lifecycle.md` para el contrato completo.

## Máquina de estados

```
IDLE → PREPARING → FOCUS → PAUSED → FOCUS
                    ↓
                  BREAK → FOCUS (next cycle)
                    ↓
                COMPLETED
```

## Permisos de Android

| Permiso | Uso |
|---------|-----|
| Usage Access | Detectar aplicación en primer plano (red de seguridad del bloqueo) |
| Accessibility Service | Intervenir al abrir app bloqueada |
| Foreground Service | Notificación persistente y proceso vivo; el bloqueo se rearma desde estado nativo |
| Notifications | Notificar estado de sesión |

Ver `specs/permissions.md` y `specs/blocking.md`.

## Testing

```bash
# Unit tests
flutter test
```

## Estructura de datos

### focus_sessions (Drift/SQLite)
| Campo | Tipo | Descripción |
|-------|------|-------------|
| id | int | Primary key |
| task | String | Intención del usuario |
| started_at | DateTime | Inicio de sesión |
| ended_at | DateTime? | Fin de sesión |
| planned_seconds | int | Duración planeada |
| actual_seconds | int | Duración real **enfocada** (excluye pausas y descansos) |
| status | String | Estado actual |
| cycles | int | Ciclos planeados |
| completed_cycles | int | Ciclos completados |
| interruptions | int | Interrupciones |
| blocked_attempts | int | Intentos de abrir apps bloqueadas |
| score | int | Puntaje de la sesión |

### Blocked apps (SharedPreferences)

Las apps bloqueadas se guardan como JSON en SharedPreferences (clave
`blockedApps`), cada entrada con `packageName`, `appName` y `enabled`.
El snapshot de la sesión en vivo (`activeRunSnapshot`) también vive en
SharedPreferences para poder reanudar fase/ciclo/pausa tras un kill del
proceso.

## Foco del producto

> "El usuario debe iniciar FocusLock, dejar el teléfono, y olvidarse de la aplicación hasta que termine la sesión."

Evitar:
- Notificaciones innecesarias
- Gamificación excesiva
- Animaciones distractantes
- Analytics que incentiven revisar el teléfono

## License

MIT
