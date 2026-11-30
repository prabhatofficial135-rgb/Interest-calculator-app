import '../domain/local_date.dart';
import '../domain/rational.dart';

// Money formatting / parsing in en_IN style (₹5,00,000). Exact: works on
// integer paise, never on `double`.

/// Groups an unsigned digit string the Indian way: 12,34,56,789.
String groupIndian(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// Formats integer paise: ₹5,00,000 or ₹2,066.67 (paise shown only when
/// non-zero unless [forceDecimals]).
String formatPaise(int paise, {bool symbol = true, bool forceDecimals = false}) {
  final negative = paise < 0;
  final abs = paise.abs();
  final rupees = abs ~/ 100;
  final p = abs % 100;
  final buf = StringBuffer();
  if (negative) buf.write('−');
  if (symbol) buf.write('₹');
  buf.write(groupIndian(rupees.toString()));
  if (p != 0 || forceDecimals) {
    buf.write('.');
    buf.write(p.toString().padLeft(2, '0'));
  }
  return buf.toString();
}

/// Plain machine-readable rupees with 2 decimals ("500000.00"), for CSV.
String plainRupees(int paise) {
  final negative = paise < 0;
  final abs = paise.abs();
  return '${negative ? '-' : ''}${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Parses user input like "5,00,000", "₹ 1500.5", "20000.75" into integer
/// paise. Returns null for empty/invalid input or more than 2 decimals.
int? parseRupeesToPaise(String input) {
  final cleaned = input.replaceAll(RegExp(r'[₹,\s]'), '');
  if (cleaned.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d{0,2})?$').hasMatch(cleaned)) return null;
  final r = Rational.parse(cleaned) * Rational.fromInt(100);
  if (!r.isInteger) return null;
  final v = r.numerator;
  if (v > BigInt.from(999999999999999)) return null; // ₹9,99,99,99,99,999.99
  return v.toInt();
}

/// Parses a rate such as "2", "1.5", "24". Returns null if invalid/negative.
Rational? parseRate(String input) {
  final cleaned = input.replaceAll(RegExp(r'[%₹\s]'), '');
  if (cleaned.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(cleaned)) return null;
  return Rational.parse(cleaned);
}

/// Paise for display in an editable text field ("20000" or "2066.67").
String paiseToInput(int paise) {
  final r = paise ~/ 100;
  final p = paise % 100;
  return p == 0 ? '$r' : '$r.${p.toString().padLeft(2, '0')}';
}

String formatDate(LocalDate d) => d.toDmy();

String formatDateTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Digits only, for phone links. Adds India's +91 to 10-digit numbers.
String whatsappNumber(String phone) {
  var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0') && digits.length == 11) digits = digits.substring(1);
  if (digits.length == 10) digits = '91$digits';
  return digits;
}
