import '../../domain/entities.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../db/database.dart';

/// Conversions between Drift rows and domain entities.
extension PersonRowX on PersonRow {
  Person toDomain() => Person(id: id, name: name, phone: phone, notes: notes);
}

extension LoanRowX on LoanRow {
  Loan toDomain() => Loan(
        id: id,
        personId: personId,
        direction: LoanDirection.fromCode(direction),
        originalPrincipalPaise: originalPrincipalPaise,
        startDate: LocalDate.parse(startDate),
        terms: InterestTerms(
          rate: Rational.parse(rate),
          rateMode: RateMode.fromCode(rateMode),
          type: InterestType.fromCode(interestType),
          frequency: CompoundFrequency.fromCode(compoundFrequency),
          compoundExemption: compoundExemption,
        ),
        rounding: Rounding.fromCode(rounding),
        status: LoanStatus.fromCode(status),
        settledDate: settledDate == null ? null : LocalDate.parse(settledDate!),
        notes: notes,
        createdAt: createdAt,
      );
}

extension PaymentRowX on PaymentRow {
  Payment toDomain() => Payment(
        id: id,
        loanId: loanId,
        date: LocalDate.parse(date),
        amountPaise: amountPaise,
        rule: AllocationRule.fromCode(allocationRule),
        note: note,
        createdAt: createdAt,
      );
}

extension TransactionLogRowX on TransactionLogRow {
  LogEntry toDomain() => LogEntry(
        id: id,
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
        personId: personId,
        loanId: loanId,
        paymentId: paymentId,
        direction: direction == null ? null : LoanDirection.fromCode(direction!),
        type: TransactionType.fromCode(type),
        amountPaise: amountPaise,
        principalBeforePaise: principalBeforePaise,
        pendingBeforePaise: pendingBeforePaise,
        principalAfterPaise: principalAfterPaise,
        pendingAfterPaise: pendingAfterPaise,
        note: note,
      );
}
