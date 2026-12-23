import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'app_database.g.dart';

class FocusSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get task => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get plannedSeconds => integer()();
  IntColumn get actualSeconds => integer()();
  TextColumn get status => text()();
  IntColumn get cycles => integer()();
  IntColumn get completedCycles => integer().withDefault(const Constant(0))();
  IntColumn get interruptions => integer().withDefault(const Constant(0))();
  IntColumn get blockedAttempts => integer().withDefault(const Constant(0))();
  IntColumn get score => integer().withDefault(const Constant(0))();

  /// Enforcement mode the session was started with ('strict' / 'normal').
  /// A session keeps its own mode: changing the global setting later must not
  /// weaken a strict session that is already running (ADR-003).
  TextColumn get enforcementLevel =>
      text().withDefault(const Constant('normal'))();
}

@DriftDatabase(tables: [FocusSessions])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(focusSessions, focusSessions.enforcementLevel);
          }
        },
      );

  Future<FocusSession?> getActiveSession() {
    return (select(focusSessions)
          ..where((t) => t.status.isIn(['running', 'paused', 'preparing']))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<List<FocusSession>> getAllSessions() {
    return (select(focusSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get();
  }

  Future<List<FocusSession>> getCompletedSessions() {
    return (select(focusSessions)
          ..where((t) => t.status.equals('completed'))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get();
  }

  Future<void> invalidateActiveSessions() async {
    await customUpdate(
      'UPDATE focus_sessions SET status = ?, ended_at = ? WHERE status IN (?, ?, ?)',
      variables: [
        Variable<String>('interrupted'),
        Variable<DateTime>(DateTime.now()),
        Variable<String>('running'),
        Variable<String>('paused'),
        Variable<String>('preparing'),
      ],
    );
  }

  Future<Duration> getTotalFocusTime() async {
    final result = await customSelect(
      'SELECT SUM(actual_seconds) as total FROM focus_sessions WHERE status = ?',
      variables: [Variable<String>('completed')],
    ).getSingleOrNull();
    final total = result?.data['total'] as int? ?? 0;
    return Duration(seconds: total);
  }

  Future<int> getCompletedSessionCount() async {
    final count = focusSessions.id.count();
    final query = selectOnly(focusSessions)
      ..addColumns([count])
      ..where(focusSessions.status.equals('completed'));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> getCurrentStreak() async {
    final sessions = await getCompletedSessions();
    if (sessions.isEmpty) return 0;

    final dates = sessions
        .map((s) => DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    int streak = 0;
    final now = DateTime.now();
    var expectedDate = DateTime(now.year, now.month, now.day);

    // Si hoy aún no hay sesión completada, la racha sigue viva desde ayer
    // (el usuario todavía tiene el día para mantenerla).
    if (!dates.contains(expectedDate)) {
      expectedDate = DateTime(
          expectedDate.year, expectedDate.month, expectedDate.day - 1);
    }

    for (final date in dates) {
      if (date.isAfter(expectedDate)) {
        continue;
      } else if (date.isAtSameMomentAs(expectedDate)) {
        streak++;
        // Calendar arithmetic: subtracting a fixed 24h Duration across a DST
        // boundary lands on 23:00 of the wrong day and breaks the match.
        expectedDate = DateTime(
            expectedDate.year, expectedDate.month, expectedDate.day - 1);
      } else if (date.isBefore(expectedDate)) {
        break;
      }
    }
    return streak;
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'focuslock.sqlite3'));
    return NativeDatabase.createInBackground(file);
  });
}