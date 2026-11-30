import 'local_date.dart';
import 'rational.dart';

/// Elapsed calendar time between two dates as years, months and leftover days.
///
/// Whole months are counted with the anchor-day method from the START date
/// (each candidate end is `start.addMonths(n)`, clamped to month end); the
/// remaining days are counted exactly. Leftover days are charged at 1/30 of a
/// month: monthsFactor = years*12 + months + days/30.
class DateSpan {
  final int years;
  final int months; // 0..11
  final int days; // leftover days after whole months

  const DateSpan(this.years, this.months, this.days);

  static const DateSpan zero = DateSpan(0, 0, 0);

  /// Throws [ArgumentError] if [start] is after [end].
  factory DateSpan.between(LocalDate start, LocalDate end) {
    if (start.isAfter(end)) {
      throw ArgumentError('Start date ${start.toIso()} is after end date ${end.toIso()}');
    }
    // Initial estimate from calendar fields, then correct.
    var total = (end.year - start.year) * 12 + (end.month - start.month);
    if (total < 0) total = 0;
    while (total > 0 && start.addMonths(total).isAfter(end)) {
      total--;
    }
    while (!start.addMonths(total + 1).isAfter(end)) {
      total++;
    }
    final anchor = start.addMonths(total);
    final days = anchor.daysUntil(end);
    return DateSpan(total ~/ 12, total % 12, days);
  }

  int get totalMonths => years * 12 + months;

  /// years*12 + months + days/30, exact.
  Rational get monthsFactor =>
      Rational(BigInt.from(totalMonths * 30 + days), BigInt.from(30));

  bool get isZero => years == 0 && months == 0 && days == 0;

  @override
  bool operator ==(Object other) =>
      other is DateSpan && other.years == years && other.months == months && other.days == days;

  @override
  int get hashCode => Object.hash(years, months, days);

  @override
  String toString() => '$years yrs $months mths $days days';
}
