import 'rational.dart';

/// Exact EMI (reducing balance) calculation. Pure Dart.
///
/// EMI = P·r·(1+r)^n / ((1+r)^n − 1), with r = monthly rate / 100 and n the
/// number of monthly instalments. When r = 0, EMI = P / n.
class EmiResult {
  final Rational emi;
  final Rational totalPayment;
  final Rational totalInterest;
  const EmiResult({required this.emi, required this.totalPayment, required this.totalInterest});
}

EmiResult calculateEmi({required Rational principal, required Rational monthlyRatePercent, required int months}) {
  if (months <= 0) throw ArgumentError('months must be > 0');
  if (principal.isNegative) throw ArgumentError('principal must be >= 0');
  if (monthlyRatePercent.isNegative) throw ArgumentError('rate must be >= 0');
  final n = Rational.fromInt(months);
  Rational emi;
  if (monthlyRatePercent.isZero) {
    emi = principal / n;
  } else {
    final r = monthlyRatePercent / Rational.fromInt(100);
    final growth = (Rational.one + r).pow(months);
    emi = principal * r * growth / (growth - Rational.one);
  }
  final total = emi * n;
  return EmiResult(emi: emi, totalPayment: total, totalInterest: total - principal);
}
