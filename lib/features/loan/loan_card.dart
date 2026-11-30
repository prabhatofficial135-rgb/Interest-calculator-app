import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/ledger_view.dart';
import '../common/widgets.dart';

/// Loan summary card: direction badge, principal, interest, rate, start date,
/// live elapsed time and total.
class LoanCard extends StatelessWidget {
  final LoanView view;
  final bool showPerson;
  final VoidCallback? onTap;
  const LoanCard({super.key, required this.view, this.showPerson = true, this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final loan = view.loan;
    final color = AppColors.forDirection(loan.direction);
    final c = view.computation;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 5))),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  DirectionBadge(loan.direction),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      showPerson ? view.person.name : s.loanNumber(loan.id),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (view.isSettled)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(s.settled, style: theme.textTheme.labelMedium),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Metric(s.originalPrincipal, formatPaise(view.originalPrincipalPaise))),
                  Expanded(child: Metric(s.currentPrincipal, formatPaise(view.principalPaise), emphasize: true)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Metric(s.pendingInterest, formatPaise(view.pendingInterestPaise))),
                  Expanded(child: Metric(s.currentPeriodInterest, formatPaise(view.currentAccruedPaise))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Metric(s.rate, s.rateText(loan.terms))),
                  Expanded(child: Metric(s.interestTypeLabel, s.termsTypeText(loan.terms))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Metric(s.startDate, formatDate(loan.startDate))),
                  Expanded(
                    child: Metric(
                      view.isSettled ? s.settledOn(formatDate(loan.settledDate ?? c.asOf)) : s.elapsedLabel,
                      s.elapsed(c.elapsed),
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      view.isLend ? s.totalReceivable : s.totalPayable,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  MoneyText(
                    view.totalPayablePaise,
                    color: color,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              if (c.hasOverpayment) ...[
                const SizedBox(height: 8),
                OverpaymentBanner(amountPaise: view.refundDuePaise),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class OverpaymentBanner extends StatelessWidget {
  final int amountPaise;
  const OverpaymentBanner({super.key, required this.amountPaise});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.refundDue(formatPaise(amountPaise)),
              style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
