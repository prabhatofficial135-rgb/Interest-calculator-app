import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../../domain/interest_engine.dart';
import '../../domain/ledger_view.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../history/history_tile.dart';
import '../navigation.dart';
import 'loan_card.dart';

/// Loan detail: card, actions, step-by-step audit ledger, payments with
/// running balance and the loan's own history.
class LoanDetailScreen extends ConsumerWidget {
  final int loanId;
  const LoanDetailScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final view = ref.watch(loanViewProvider(loanId));
    if (view == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ref.watch(ledgerViewProvider).isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(child: Text(s.notFound)),
      );
    }
    final logs = (ref.watch(logsProvider).value ?? const <LogEntry>[]).where((l) => l.loanId == loanId).toList();
    final settled = view.isSettled;

    return Scaffold(
      appBar: AppBar(
        title: Text(view.person.name, overflow: TextOverflow.ellipsis),
        actions: [
          // M6: PDF statement action
          IconButton(
            tooltip: s.editLoan,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => openLoanForm(context, loanId: loanId),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'settle':
                  settleLoanFlow(context, ref, view);
                case 'reopen':
                  reopenLoanFlow(context, ref, view);
                case 'delete':
                  deleteLoanFlow(context, ref, view);
                case 'person':
                  openPerson(context, view.person.id);
              }
            },
            itemBuilder: (_) => [
              if (settled)
                PopupMenuItem(value: 'reopen', child: Text(s.reopenLoan))
              else
                PopupMenuItem(value: 'settle', child: Text(s.settleLoan)),
              PopupMenuItem(value: 'person', child: Text(s.openPersonLedger)),
              PopupMenuItem(value: 'delete', child: Text(s.deleteLoan)),
            ],
          ),
        ],
      ),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            LoanCard(view: view, showPerson: false),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('add-payment'),
                    onPressed: settled ? null : () => openPaymentForm(context, loanId),
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(s.addPayment),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('settle-reopen'),
                    onPressed: () =>
                        settled ? reopenLoanFlow(context, ref, view) : settleLoanFlow(context, ref, view),
                    icon: Icon(settled ? Icons.replay : Icons.task_alt),
                    label: Text(settled ? s.reopenLoan : s.settleLoan),
                  ),
                ),
              ],
            ),
            if (settled)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(s.settledHint, style: Theme.of(context).textTheme.bodySmall),
              ),
            if (view.loan.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(view.loan.notes, style: Theme.of(context).textTheme.bodyMedium),
            ],
            SectionHeader(s.auditLedger),
            AuditLedger(view: view),
            SectionHeader(s.payments),
            PaymentsList(view: view),
            SectionHeader(s.history),
            if (logs.isEmpty)
              Text(s.noHistory)
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < logs.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      HistoryTile(entry: logs[i], personName: view.person.name, showPerson: false),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Step-by-step calculation: periods and payments in order.
class AuditLedger extends StatelessWidget {
  final LoanView view;
  const AuditLedger({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final r = view.loan.rounding;
    String m(Rational x) => formatPaise(r.apply(x));
    final rows = <Widget>[];
    for (final e in view.computation.entries) {
      switch (e) {
        case final InterestPeriodEntry period:
          final toLabel = period.isCurrent && !view.isSettled && period.to == view.computation.asOf ? s.today : formatDate(period.to);
          rows.add(_LedgerRow(
            icon: Icons.schedule,
            color: theme.colorScheme.primary,
            title: s.periodTitle(period.index, formatDate(period.from), toLabel),
            lines: [
              s.elapsed(period.span),
              s.interestOn(m(period.principal), m(period.interest)),
            ],
          ));
        case final PaymentEntry pay:
          rows.add(_LedgerRow(
            icon: Icons.payments_outlined,
            color: AppColors.forDirection(view.loan.direction),
            title: s.paymentTitle(formatDate(pay.payment.date), formatPaise(pay.payment.amountPaise)),
            lines: [
              s.allocation(m(pay.toInterest), m(pay.toPrincipal)),
              s.afterState(m(pay.principalAfter), m(pay.pendingAfter)),
              if (pay.payment.rule != AllocationRule.interestFirst) s.ruleLabel(pay.payment.rule),
              if (pay.isOverpayment) s.overpaidBy(m(pay.excess)),
            ],
            warning: pay.isOverpayment,
          ));
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...rows,
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                children: [
                  LabeledValue(s.currentPrincipal, formatPaise(view.principalPaise)),
                  LabeledValue(s.pendingInterest, formatPaise(view.pendingInterestPaise)),
                  LabeledValue(s.currentPeriodInterest, formatPaise(view.currentAccruedPaise)),
                  if (view.computation.hasOverpayment)
                    LabeledValue(s.refundable, formatPaise(view.refundDuePaise), color: AppColors.warning),
                  LabeledValue(
                    view.isLend ? s.totalReceivable : s.totalPayable,
                    formatPaise(view.totalPayablePaise),
                    bold: true,
                    color: AppColors.forDirection(view.loan.direction),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final List<String> lines;
  final bool warning;
  const _LedgerRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.lines,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                for (final l in lines)
                  Text(
                    l,
                    style: theme.textTheme.bodySmall?.copyWith(color: warning ? AppColors.warning : null),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Payments newest last, with running balance (principal + pending).
class PaymentsList extends StatelessWidget {
  final LoanView view;
  const PaymentsList({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final entries = view.computation.paymentEntries.toList();
    if (entries.isEmpty) return Text(s.noPayments);
    final byId = {for (final p in view.payments) p.id: p};
    final r = view.loan.rounding;
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              key: Key('payment-${entries[i].payment.id}'),
              onTap: view.isSettled
                  ? null
                  : () => openPaymentForm(context, view.loan.id, payment: byId[entries[i].payment.id]),
              leading: CircleAvatar(
                backgroundColor: AppColors.softForDirection(view.loan.direction),
                foregroundColor: AppColors.forDirection(view.loan.direction),
                child: Text('${i + 1}'),
              ),
              title: Text('${formatDate(entries[i].payment.date)} · ${formatPaise(entries[i].payment.amountPaise)}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                [
                  s.allocation(formatPaise(r.apply(entries[i].toInterest)), formatPaise(r.apply(entries[i].toPrincipal))),
                  if (entries[i].payment.note.isNotEmpty) entries[i].payment.note,
                ].join('\n'),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(s.balance, style: theme.textTheme.labelSmall),
                  Text(formatPaise(r.apply(entries[i].balanceAfter)),
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
              isThreeLine: entries[i].payment.note.isNotEmpty,
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> settleLoanFlow(BuildContext context, WidgetRef ref, LoanView view) async {
  final s = S.of(context);
  final today = ref.read(todayProvider);
  var first = view.loan.startDate;
  for (final p in view.payments) {
    if (p.date.isAfter(first)) first = p.date;
  }
  var date = today;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(s.settleLoan),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.settleExplain),
            const SizedBox(height: 12),
            LabeledValue(view.isLend ? s.totalReceivable : s.totalPayable, formatPaise(view.totalPayablePaise),
                bold: true),
            const SizedBox(height: 12),
            DateField(
              label: s.settledDate,
              value: date,
              firstDate: first,
              lastDate: today,
              onChanged: (d) => setState(() => date = d),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            key: const Key('confirm-settle'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.settleLoan),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(ledgerRepositoryProvider).settleLoan(view.loan.id, date);
    if (context.mounted) showSnack(context, s.loanSettledMsg);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

Future<void> reopenLoanFlow(BuildContext context, WidgetRef ref, LoanView view) async {
  final s = S.of(context);
  final ok = await confirmDialog(context, title: s.reopenLoan, message: s.reopenExplain, confirmLabel: s.reopenLoan);
  if (!ok || !context.mounted) return;
  try {
    await ref.read(ledgerRepositoryProvider).reopenLoan(view.loan.id);
    if (context.mounted) showSnack(context, s.loanReopenedMsg);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

Future<void> deleteLoanFlow(BuildContext context, WidgetRef ref, LoanView view) async {
  final s = S.of(context);
  final ok = await confirmDialog(
    context,
    title: s.deleteLoan,
    message: s.deleteLoanConfirm(view.payments.length),
    confirmLabel: s.delete,
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  try {
    await ref.read(ledgerRepositoryProvider).deleteLoan(view.loan.id);
    if (context.mounted) {
      Navigator.of(context).pop();
      showSnack(context, s.loanDeletedMsg);
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// Clamp helper used by forms.
LocalDate clampDate(LocalDate d, LocalDate min, LocalDate max) => d.isBefore(min) ? min : (d.isAfter(max) ? max : d);
