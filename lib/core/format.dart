import 'package:intl/intl.dart';

/// South African formatting: 24-hour times, day-first dates.
abstract final class Fmt {
  static final _time = DateFormat('HH:mm');
  static final _day = DateFormat('EEE d MMM', 'en_ZA');
  static final _dayLong = DateFormat('EEEE, d MMMM', 'en_ZA');
  static final _dayYear = DateFormat('d MMM yyyy', 'en_ZA');
  static final _weekday = DateFormat('EEE', 'en_ZA');
  static final _month = DateFormat('MMMM yyyy', 'en_ZA');

  static String time(DateTime d) => _time.format(d);
  static String day(DateTime d) => _day.format(d);
  static String dayLong(DateTime d) => _dayLong.format(d);
  static String dayYear(DateTime d) => _dayYear.format(d);
  static String weekday(DateTime d) => _weekday.format(d);
  static String month(DateTime d) => _month.format(d);
  static String range(DateTime a, DateTime b) => '${time(a)} – ${time(b)}';

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// "Today", "Tomorrow", "Yesterday" or "Fri 28 Nov".
  static String relativeDay(DateTime d, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    final diff = target.difference(today).inDays;
    return switch (diff) { 0 => 'Today', 1 => 'Tomorrow', -1 => 'Yesterday', _ => day(d) };
  }

  /// "8h 05m" / "45m".
  static String duration(Duration d) {
    final neg = d.isNegative;
    final a = d.abs();
    final h = a.inHours;
    final m = a.inMinutes.remainder(60);
    final s = h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${m}m';
    return neg ? '-$s' : s;
  }

  /// Decimal hours for totals, e.g. "36.5".
  static String hours(Duration d) {
    final v = d.inMinutes / 60;
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  /// "in 2h 10m", "3h ago", "just now".
  static String fromNow(DateTime d, DateTime now) {
    final diff = d.difference(now);
    if (diff.inMinutes.abs() < 1) return 'just now';
    if (diff.isNegative) {
      final a = diff.abs();
      if (a.inHours < 1) return '${a.inMinutes}m ago';
      if (a.inHours < 24) return '${a.inHours}h ago';
      if (a.inDays < 7) return '${a.inDays}d ago';
      return day(d);
    }
    return 'in ${duration(diff)}';
  }

  static String distance(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';
}
