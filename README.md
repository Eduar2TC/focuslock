# FocusLock

Concentration enforcement system for Android.

FocusLock is not a Pomodoro timer. It is a system that helps the user physically put the phone down during focused work sessions.

**INTENTION + ENFORCEMENT + FEEDBACK**

## Screenshots

| Home | Pre-session |
|------|-------------|
| ![Home](screenshots/home.png) | ![Pre-session](screenshots/pre-session.png) |

| Settings | Statistics |
|----------|------------|
| ![Settings](screenshots/settings.png) | ![Statistics](screenshots/statistics.png) |

| Blocked apps |
|--------------|
| <img src="screenshots/apps.png" width="400" alt="Blocked apps" /> |

## Main features

- Configurable focus sessions (5-120 minutes)
- Blocking of distracting apps through an Accessibility Service
- Local-first persistence (no backend)
- Performance score and streaks
- Dark mode
- Extremely minimal UI during sessions

## Requirements

- Flutter 3.27+
- Android SDK 24+ (Android 7.0)
- Java 17

## Installation

```bash
cd focuslock
flutter pub get
flutter build apk
```

## Architecture

Clean Architecture + feature-first organization:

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

## Technology stack

| Layer | Technology |
|-------|------------|
| UI | Flutter + Material 3 |
| State | Riverpod |
| Routing | GoRouter |
| Database | Drift (SQLite) |
| Preferences | SharedPreferences |
| Android | Kotlin + MethodChannel |

## Pomodoro engine

The timer uses `endTimestamp` as the source of truth for the remaining time; `Timer.periodic(1s)` only fires the tick and the calculation. This guarantees accuracy after Android suspends the app.

```dart
remaining = endTimestamp - DateTime.now()
```

See `specs/session-lifecycle.md` for the full contract.

## State machine

```
IDLE → PREPARING → FOCUS → PAUSED → FOCUS
                    ↓
                  BREAK → FOCUS (next cycle)
                    ↓
                COMPLETED
```

## Android permissions

| Permission | Use |
|------------|-----|
| Usage Access | Detect foreground app (safety net for blocking) |
| Accessibility Service | Intervene when a blocked app is opened |
| Foreground Service | Persistent notification and live process; blocking rearms from native state |
| Notifications | Notify session status |

See `specs/permissions.md` and `specs/blocking.md`.

## Testing

```bash
# Unit tests
flutter test
```

## Data structure

### focus_sessions (Drift/SQLite)
| Field | Type | Description |
|-------|------|-------------|
| id | int | Primary key |
| task | String | User intention |
| started_at | DateTime | Session start |
| ended_at | DateTime? | Session end |
| planned_seconds | int | Planned duration |
| actual_seconds | int | Actual focused time (excludes pauses and breaks) |
| status | String | Current state |
| cycles | int | Planned cycles |
| completed_cycles | int | Completed cycles |
| interruptions | int | Interruptions |
| blocked_attempts | int | Attempts to open blocked apps |
| score | int | Session score |

### Blocked apps (SharedPreferences)

Blocked apps are stored as JSON in SharedPreferences (key `blockedApps`), each entry with `packageName`, `appName` and `enabled`. The live session snapshot (`activeRunSnapshot`) also lives in SharedPreferences so that phase/cycle/pause can be restored after a process kill.

## Product focus

> "The user should start FocusLock, put the phone down, and forget about the app until the session ends."

Avoid:
- Unnecessary notifications
- Excessive gamification
- Distracting animations
- Analytics that encourage checking the phone

## License

MIT
