import 'rational.dart';

/// High-precision fixed-point helpers on BigInt (no `double`).
///
/// Only needed for pro-rata compounding of a partial period, where
/// (1 + i)^(p/q) is irrational in general. Computed with 60 decimal digits,
/// which is far below a paisa for any realistic principal.
class FixedPoint {
  FixedPoint._();

  static final BigInt scale = BigInt.from(10).pow(60);

  static BigInt _fromRational(Rational r) => (r.numerator * scale) ~/ r.denominator;

  static BigInt _mul(BigInt a, BigInt b) => (a * b) ~/ scale;
  static BigInt _div(BigInt a, BigInt b) => (a * scale) ~/ b;

  /// Natural log of x (x > 0) via ln(x) = 2·atanh((x-1)/(x+1)).
  static BigInt _ln(BigInt x) {
    if (x <= BigInt.zero) throw ArgumentError('ln of non-positive');
    final z = _div(x - scale, x + scale);
    final z2 = _mul(z, z);
    var term = z;
    var sum = BigInt.zero;
    var k = 1;
    while (term != BigInt.zero) {
      sum += term ~/ BigInt.from(k);
      term = _mul(term, z2);
      k += 2;
      if (k > 100000) break;
    }
    return sum * BigInt.two;
  }

  static BigInt _exp(BigInt y) {
    var sum = scale;
    var term = scale;
    var k = 1;
    while (true) {
      term = _mul(term, y) ~/ BigInt.from(k);
      if (term == BigInt.zero) break;
      sum += term;
      k++;
      if (k > 100000) break;
    }
    return sum;
  }

  /// base^exponent for base > 0 and a rational exponent, as a Rational with
  /// denominator 10^60.
  static Rational pow(Rational base, Rational exponent) {
    if (exponent.isZero) return Rational.one;
    if (exponent.isInteger && !exponent.isNegative) {
      return base.pow(exponent.numerator.toInt());
    }
    final lnB = _ln(_fromRational(base));
    final y = (lnB * exponent.numerator) ~/ exponent.denominator;
    return Rational(_exp(y), scale);
  }
}
