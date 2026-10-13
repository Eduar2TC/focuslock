import 'package:focuslock/core/extensions/extensions.dart';

extension CalendarDate on DateTime {
  /// Calendar-day addition that is immune to DST transitions.
  ///
  /// `DateTime.subtract(Duration(days: n))` moves by a fixed 24h *n which
  /// lands on 23:00 or 01:00 of a neighbouring day when a DST change occurs
  /// inside the window, breaking day-key comparisons. Operating on the
  /// calendar components instead always yields midnight of the target day.
  DateTime addDays(int days) => DateTime(year, month, day + days);
}

/// Best run of consecutive calendar days present in [days].
///
/// DST-safe: consecutive-ness is decided with [CalendarDate.addDays] instead
/// of `DateTime.difference`, which reports 23h or 25h across a DST boundary.
int computeBestStreak(Iterable<DateTime> days) {
  final sorted = days.map((d) => d.startOfDay).toSet().toList()..sort();
  var best = 0;
  var run = 0;
  DateTime? prev;
  for (final day in sorted) {
    if (prev != null && day == prev.addDays(1)) {
      run++;
    } else {
      run = 1;
    }
    if (run > best) best = run;
    prev = day;
  }
  return best;
}
