import 'entities.dart';
import 'local_date.dart';
import 'models.dart';

/// Filters for the global transaction history. Pure Dart.
class HistoryFilter {
  final int? personId;
  final LoanDirection? direction;
  final TransactionType? type;
  final LocalDate? from;
  final LocalDate? to;

  /// Matches the person's name (case-insensitive) or the amount in rupees
  /// ("20000", "20,000", "₹20000.50").
  final String query;

  const HistoryFilter({this.personId, this.direction, this.type, this.from, this.to, this.query = ''});

  bool get isEmpty =>
      personId == null && direction == null && type == null && from == null && to == null && query.trim().isEmpty;

  HistoryFilter copyWith({
    int? Function()? personId,
    LoanDirection? Function()? direction,
    TransactionType? Function()? type,
    LocalDate? Function()? from,
    LocalDate? Function()? to,
    String? query,
  }) =>
      HistoryFilter(
        personId: personId == null ? this.personId : personId(),
        direction: direction == null ? this.direction : direction(),
        type: type == null ? this.type : type(),
        from: from == null ? this.from : from(),
        to: to == null ? this.to : to(),
        query: query ?? this.query,
      );

  bool matches(LogEntry e, String personName) {
    if (personId != null && e.personId != personId) return false;
    if (direction != null && e.direction != direction) return false;
    if (type != null && e.type != type) return false;
    final day = LocalDate.fromDateTime(e.timestamp);
    if (from != null && day.isBefore(from!)) return false;
    if (to != null && day.isAfter(to!)) return false;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (personName.toLowerCase().contains(q)) return true;
    final digits = q.replaceAll(RegExp(r'[₹,\s]'), '');
    if (digits.isNotEmpty && RegExp(r'^\d+(\.\d{0,2})?$').hasMatch(digits) && e.amountPaise != null) {
      final amount = e.amountPaise!;
      final whole = '${amount ~/ 100}';
      final exact = '$whole.${(amount % 100).toString().padLeft(2, '0')}';
      if (digits.contains('.')) return exact.startsWith(digits);
      return whole.contains(digits);
    }
    return false;
  }

  List<LogEntry> apply(List<LogEntry> logs, String Function(int personId) nameOf) =>
      [for (final e in logs) if (matches(e, nameOf(e.personId))) e];
}
