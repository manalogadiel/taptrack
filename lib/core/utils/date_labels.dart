const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `Monday, December 8, 2026`
String longDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}, ${d.year}';

/// `Mon, Dec 8, 2026`
String shortDate(DateTime d) =>
    '${_weekdays[d.weekday - 1].substring(0, 3)}, '
    '${_months[d.month - 1].substring(0, 3)} ${d.day}, ${d.year}';

/// `8:05 AM`
String clockTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// `2026-12-08`, for file names.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// `13:30` → `1:30 PM`; returns the input unchanged if it isn't `HH:mm`.
String clockFromHhmm(String hhmm) {
  final parts = hhmm.split(':');
  final h = parts.length == 2 ? int.tryParse(parts[0]) : null;
  final m = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (h == null || m == null) return hhmm;
  return clockTime(DateTime(2000, 1, 1, h, m));
}

/// Minutes since midnight for `HH:mm`, or null.
int? minutesOfHhmm(String hhmm) {
  final parts = hhmm.split(':');
  final h = parts.length == 2 ? int.tryParse(parts[0]) : null;
  final m = parts.length == 2 ? int.tryParse(parts[1]) : null;
  return h == null || m == null ? null : h * 60 + m;
}
