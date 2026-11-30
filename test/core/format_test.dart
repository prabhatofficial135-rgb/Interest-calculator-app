import 'package:byaj_book/core/format.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Indian digit grouping', () {
    expect(groupIndian('0'), '0');
    expect(groupIndian('999'), '999');
    expect(groupIndian('1000'), '1,000');
    expect(groupIndian('500000'), '5,00,000');
    expect(groupIndian('123456789'), '12,34,56,789');
  });

  test('formatPaise shows en_IN rupees, paise only when non-zero', () {
    expect(formatPaise(50000000), '₹5,00,000');
    expect(formatPaise(72000000), '₹7,20,000');
    expect(formatPaise(206667), '₹2,066.67');
    expect(formatPaise(0), '₹0');
    expect(formatPaise(-150000), '−₹1,500');
    expect(formatPaise(100, forceDecimals: true), '₹1.00');
    expect(formatPaise(12345, symbol: false), '123.45');
  });

  test('parseRupeesToPaise is exact and rejects bad input', () {
    expect(parseRupeesToPaise('5,00,000'), 50000000);
    expect(parseRupeesToPaise('₹ 1500.5'), 150050);
    expect(parseRupeesToPaise('20000.75'), 2000075);
    expect(parseRupeesToPaise('0.1'), 10);
    expect(parseRupeesToPaise(''), isNull);
    expect(parseRupeesToPaise('1.234'), isNull);
    expect(parseRupeesToPaise('abc'), isNull);
    expect(parseRupeesToPaise('-5'), isNull);
  });

  test('parseRate and paiseToInput round-trip', () {
    expect(parseRate('2'), Rational.fromInt(2));
    expect(parseRate('1.25'), Rational.fromInt(5, 4));
    expect(parseRate('24%'), Rational.fromInt(24));
    expect(parseRate('-1'), isNull);
    expect(parseRate(''), isNull);
    expect(paiseToInput(2000000), '20000');
    expect(parseRupeesToPaise(paiseToInput(206667)), 206667);
  });

  test('dates and WhatsApp numbers', () {
    expect(formatDate(LocalDate(2017, 1, 1)), '01/01/2017');
    expect(whatsappNumber('98765 43210'), '919876543210');
    expect(whatsappNumber('09876543210'), '919876543210');
    expect(whatsappNumber('+91 98765-43210'), '919876543210');
  });
}
