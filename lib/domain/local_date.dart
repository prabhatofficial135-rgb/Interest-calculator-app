/// A calendar date without time or timezone. Pure Dart.
class LocalDate implements Comparable<LocalDate> {
  final int year;
  final int month; // 1..12
  final int day; // 1..31

  LocalDate(this.year, this.month, this.day) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'must be 1..12');
    }
    if (day < 1 || day > daysInMonth(year, month)) {
      throw ArgumentError.value(day, 'day', 'invalid for $year-$month');
    }
  }

  factory LocalDate.fromDateTime(DateTime dt) => LocalDate(dt.year, dt.month, dt.day);

  factory LocalDate.today() => LocalDate.fromDateTime(DateTime.now());

  /// Parses ISO "YYYY-MM-DD".
  factory LocalDate.parse(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso.trim());
    if (m == null) throw FormatException('Expected YYYY-MM-DD', iso);
    return LocalDate(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
  }

  static bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  static int daysInMonth(int y, int m) {
    const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (m == 2 && isLeapYear(y)) return 29;
    return days[m - 1];
  }

  /// Days since 1970-01-01 (UTC calendar arithmetic, DST-proof).
  int get epochDay => DateTime.utc(year, month, day).millisecondsSinceEpoch ~/ 86400000;

  factory LocalDate.fromEpochDay(int epochDay) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochDay * 86400000, isUtc: true);
    return LocalDate(dt.year, dt.month, dt.day);
  }

  /// Anchor-day month addition: the day-of-month of `this` is kept, clamped
  /// to the end of the target month (31 Jan + 1 month = 28/29 Feb).
  LocalDate addMonths(int months) {
    final total = year * 12 + (month - 1) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final dim = daysInMonth(y, m);
    return LocalDate(y, m, day > dim ? dim : day);
  }

  LocalDate addDays(int days) => LocalDate.fromEpochDay(epochDay + days);

  int daysUntil(LocalDate other) => other.epochDay - epochDay;

  bool isBefore(LocalDate o) => compareTo(o) < 0;
  bool isAfter(LocalDate o) => compareTo(o) > 0;

  DateTime toDateTime() => DateTime(year, month, day);

  String toIso() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  /// dd/MM/yyyy as used in Indian ledgers.
  String toDmy() =>
      '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}/${year.toString().padLeft(4, '0')}';

  @override
  int compareTo(LocalDate o) {
    if (year != o.year) return year.compareTo(o.year);
    if (month != o.month) return month.compareTo(o.month);
    return day.compareTo(o.day);
  }

  @override
  bool operator ==(Object other) =>
      other is LocalDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}
