/// Validation failures raised by repositories. The [code] is mapped to a
/// localized message in the UI.
enum LedgerError {
  nameRequired,
  amountRequired,
  invalidRate,
  startAfterToday,
  paymentBeforeStart,
  paymentInFuture,
  startAfterFirstPayment,
  loanSettled,
  settleBeforeLastPayment,
  settleBeforeStart,
  settleInFuture,
  personHasLoans,
  notFound,
  invalidBackup,
}

class LedgerException implements Exception {
  final LedgerError code;
  final String message;

  const LedgerException(this.code, [this.message = '']);

  @override
  String toString() => 'LedgerException(${code.name}${message.isEmpty ? '' : ': $message'})';
}
