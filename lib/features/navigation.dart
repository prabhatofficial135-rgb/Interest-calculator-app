import 'package:material_ui/material_ui.dart';

import '../domain/entities.dart';
import '../domain/models.dart';
import 'book/person_ledger_screen.dart';
import 'loan/loan_detail_screen.dart';
import 'loan/loan_form_screen.dart';
import 'loan/payment_form_screen.dart';

Future<void> openPerson(BuildContext context, int personId) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PersonLedgerScreen(personId: personId)));

Future<void> openLoan(BuildContext context, int loanId) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LoanDetailScreen(loanId: loanId)));

/// Create a loan (optionally for a fixed person / direction / prefilled
/// values from the calculator) or edit [loanId]. Returns the loan id.
Future<int?> openLoanForm(
  BuildContext context, {
  int? personId,
  LoanDirection? direction,
  LoanDraft? prefill,
  int? loanId,
}) =>
    Navigator.of(context).push(MaterialPageRoute<int>(
      fullscreenDialog: true,
      builder: (_) => LoanFormScreen(personId: personId, direction: direction, prefill: prefill, loanId: loanId),
    ));

Future<void> openPaymentForm(BuildContext context, int loanId, {Payment? payment}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PaymentFormScreen(loanId: loanId, payment: payment),
    ));
