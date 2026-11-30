/// Exact rational arithmetic on BigInt. Pure Dart, no Flutter imports.
///
/// Used for all money math so that no `double` is ever involved. Money
/// amounts are expressed in **paise** (1 rupee = 100 paise); interest that
/// accrues to fractions of a paisa is kept exact and only rounded for display
/// or for final values.
class Rational implements Comparable<Rational> {
  final BigInt numerator;
  final BigInt denominator; // always > 0, gcd(num, den) == 1

  Rational._(this.numerator, this.denominator);

  factory Rational(BigInt numerator, [BigInt? denominator]) {
    final den = denominator ?? BigInt.one;
    if (den == BigInt.zero) {
      throw ArgumentError('Denominator must not be zero');
    }
    var n = numerator;
    var d = den;
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final g = n.gcd(d);
    if (g != BigInt.one && g != BigInt.zero) {
      n = n ~/ g;
      d = d ~/ g;
    }
    if (n == BigInt.zero) d = BigInt.one;
    return Rational._(n, d);
  }

  factory Rational.fromInt(int value, [int denominator = 1]) =>
      Rational(BigInt.from(value), BigInt.from(denominator));

  static final Rational zero = Rational._(BigInt.zero, BigInt.one);
  static final Rational one = Rational._(BigInt.one, BigInt.one);

  /// Parses a plain decimal string such as "2", "1.5", "-0.25", "12.125".
  /// Also accepts a fraction "a/b" (used for exact serialisation).
  factory Rational.parse(String source) {
    final s = source.trim();
    if (s.isEmpty) throw FormatException('Empty number', source);
    if (s.contains('/')) {
      final parts = s.split('/');
      if (parts.length != 2) throw FormatException('Bad fraction', source);
      return Rational(BigInt.parse(parts[0].trim()), BigInt.parse(parts[1].trim()));
    }
    final match = RegExp(r'^([+-])?(\d*)(?:\.(\d*))?$').firstMatch(s);
    if (match == null || ((match.group(2) ?? '').isEmpty && (match.group(3) ?? '').isEmpty)) {
      throw FormatException('Not a decimal number', source);
    }
    final negative = match.group(1) == '-';
    final intPart = match.group(2)!.isEmpty ? '0' : match.group(2)!;
    final frac = match.group(3) ?? '';
    var n = BigInt.parse(intPart + frac);
    final d = BigInt.from(10).pow(frac.length);
    if (negative) n = -n;
    return Rational(n, d);
  }

  static Rational? tryParse(String source) {
    try {
      return Rational.parse(source);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  bool get isZero => numerator == BigInt.zero;
  bool get isNegative => numerator.isNegative;
  bool get isInteger => denominator == BigInt.one;

  Rational operator +(Rational o) => Rational(
      numerator * o.denominator + o.numerator * denominator, denominator * o.denominator);
  Rational operator -(Rational o) => Rational(
      numerator * o.denominator - o.numerator * denominator, denominator * o.denominator);
  Rational operator *(Rational o) =>
      Rational(numerator * o.numerator, denominator * o.denominator);
  Rational operator /(Rational o) {
    if (o.isZero) throw ArgumentError('Division by zero');
    return Rational(numerator * o.denominator, denominator * o.numerator);
  }

  Rational operator -() => Rational._(-numerator, denominator);

  bool operator <(Rational o) => compareTo(o) < 0;
  bool operator <=(Rational o) => compareTo(o) <= 0;
  bool operator >(Rational o) => compareTo(o) > 0;
  bool operator >=(Rational o) => compareTo(o) >= 0;

  Rational abs() => isNegative ? -this : this;

  /// Integer power (non-negative exponent).
  Rational pow(int exponent) {
    if (exponent < 0) throw ArgumentError('Negative exponent');
    return Rational(numerator.pow(exponent), denominator.pow(exponent));
  }

  static Rational min(Rational a, Rational b) => a <= b ? a : b;
  static Rational max(Rational a, Rational b) => a >= b ? a : b;

  /// Floor division to an integer.
  BigInt floor() {
    final q = numerator ~/ denominator; // truncates toward zero
    if (numerator.isNegative && q * denominator != numerator) return q - BigInt.one;
    return q;
  }

  /// Round to the nearest integer; exact halves round away from zero.
  BigInt roundHalfUp() {
    final twice = Rational(numerator * BigInt.two, denominator);
    if (isNegative) {
      return -((-twice + Rational.one).floor() ~/ BigInt.two);
    }
    return (twice + Rational.one).floor() ~/ BigInt.two;
  }

  /// Round to the nearest multiple of [step] (step > 0), halves away from zero.
  BigInt roundToMultiple(BigInt step) {
    if (step <= BigInt.zero) throw ArgumentError('step must be > 0');
    return (this / Rational(step)).roundHalfUp() * step;
  }

  /// Exact "num/den" string, suitable for lossless storage.
  String toFractionString() =>
      isInteger ? numerator.toString() : '$numerator/$denominator';

  /// Decimal string with [digits] fractional digits (half-up rounding).
  String toDecimalString([int digits = 2]) {
    final scale = BigInt.from(10).pow(digits);
    final scaled = (this * Rational(scale)).roundHalfUp();
    final neg = scaled.isNegative;
    final abs = scaled.abs().toString().padLeft(digits + 1, '0');
    if (digits == 0) return '${neg ? '-' : ''}$abs';
    final i = abs.substring(0, abs.length - digits);
    final f = abs.substring(abs.length - digits);
    return '${neg ? '-' : ''}$i.$f';
  }

  /// Shortest decimal representation if finite, else [digits] places.
  String toPlainString([int maxDigits = 6]) {
    for (var d = 0; d <= maxDigits; d++) {
      final scale = Rational(BigInt.from(10).pow(d));
      if ((this * scale).isInteger) return toDecimalString(d);
    }
    return toDecimalString(maxDigits);
  }

  @override
  int compareTo(Rational other) =>
      (numerator * other.denominator).compareTo(other.numerator * denominator);

  @override
  bool operator ==(Object other) =>
      other is Rational && other.numerator == numerator && other.denominator == denominator;

  @override
  int get hashCode => Object.hash(numerator, denominator);

  @override
  String toString() => toFractionString();
}
