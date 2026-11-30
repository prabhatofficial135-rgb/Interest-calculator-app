import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../../domain/ledger_view.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../history/history_tile.dart';
import '../loan/loan_card.dart';
import '../navigation.dart';
import 'person_form.dart';

/// Person ledger: summary header, call / WhatsApp, loan cards, history.
class PersonLedgerScreen extends ConsumerWidget {
  final int personId;
  const PersonLedgerScreen({super.key, required this.personId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final summary = ref.watch(personSummaryProvider(personId));
    if (summary == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ref.watch(ledgerViewProvider).isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(child: Text(s.notFound)),
      );
    }
    final person = summary.person;
    final logs = (ref.watch(logsProvider).value ?? const <LogEntry>[]).where((l) => l.personId == personId).toList();
    final active = summary.loans.where((l) => !l.isSettled).toList();
    final settled = summary.loans.where((l) => l.isSettled).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(person.name, overflow: TextOverflow.ellipsis),
        actions: [
          // M6: PDF statement action
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                await showPersonForm(context, person: person);
              } else if (v == 'delete') {
                final ok = await confirmDialog(context,
                    title: s.deletePerson, message: s.deletePersonConfirm, confirmLabel: s.delete, destructive: true);
                if (!ok || !context.mounted) return;
                try {
                  await ref.read(ledgerRepositoryProvider).deletePerson(personId);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(s.editPerson)),
              PopupMenuItem(value: 'delete', enabled: summary.loans.isEmpty, child: Text(s.deletePerson)),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'person-fab',
        tooltip: s.addLoanOrPayment,
        onPressed: () => _showAddMenu(context, summary),
        child: const Icon(Icons.add),
      ),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            PersonSummaryHeader(summary: summary),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: person.phone.isEmpty
                        ? null
                        : () => _launch(context, Uri(scheme: 'tel', path: person.phone)),
                    icon: const Icon(Icons.call_outlined),
                    label: Text(s.call),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: person.phone.isEmpty
                        ? null
                        : () => _launch(context, Uri.parse('https://wa.me/${whatsappNumber(person.phone)}')),
                    icon: const Icon(Icons.chat_outlined),
                    label: Text(s.whatsapp),
                  ),
                ),
              ],
            ),
            if (person.phone.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(s.noPhoneHint, style: Theme.of(context).textTheme.bodySmall),
              ),
            if (person.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(person.notes, style: Theme.of(context).textTheme.bodyMedium),
              ),
            SectionHeader(s.activeLoans),
            if (active.isEmpty)
              EmptyState(icon: Icons.receipt_long_outlined, title: s.noActiveLoans)
            else
              for (final l in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoanCard(view: l, showPerson: false, onTap: () => openLoan(context, l.loan.id)),
                ),
            if (settled.isNotEmpty) ...[
              SectionHeader(s.settledLoans),
              for (final l in settled)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LoanCard(view: l, showPerson: false, onTap: () => openLoan(context, l.loan.id)),
                ),
            ],
            SectionHeader(s.history),
            if (logs.isEmpty)
              Text(s.noHistory, style: Theme.of(context).textTheme.bodyMedium)
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < logs.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      HistoryTile(
                        entry: logs[i],
                        personName: person.name,
                        showPerson: false,
                        onTap: logs[i].loanId != null && ref.read(loanViewProvider(logs[i].loanId!)) != null
                            ? () => openLoan(context, logs[i].loanId!)
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _launch(BuildContext context, Uri uri) async {
    final s = S.of(context);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) showSnack(context, s.cannotOpenApp, error: true);
    } catch (_) {
      if (context.mounted) showSnack(context, s.cannotOpenApp, error: true);
    }
  }

  Future<void> _showAddMenu(BuildContext context, PersonSummary summary) async {
    final s = S.of(context);
    final active = summary.loans.where((l) => !l.isSettled).toList();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const DirectionBadge(LoanDirection.lend),
              title: Text(s.newLendLoan),
              subtitle: Text(s.newLendLoanHint),
              onTap: () => Navigator.pop(ctx, 'lend'),
            ),
            ListTile(
              leading: const DirectionBadge(LoanDirection.borrow),
              title: Text(s.newBorrowLoan),
              subtitle: Text(s.newBorrowLoanHint),
              onTap: () => Navigator.pop(ctx, 'borrow'),
            ),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: Text(s.addPayment),
              enabled: active.isNotEmpty,
              subtitle: active.isEmpty ? Text(s.noActiveLoans) : null,
              onTap: () => Navigator.pop(ctx, 'payment'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'lend' || choice == 'borrow') {
      final id = await openLoanForm(
        context,
        personId: personId,
        direction: choice == 'lend' ? LoanDirection.lend : LoanDirection.borrow,
      );
      if (id != null && context.mounted) await openLoan(context, id);
      return;
    }
    // Add payment: pick the loan when there is more than one.
    LoanView? target = active.length == 1 ? active.first : null;
    target ??= await showModalBottomSheet<LoanView>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(s.chooseLoan, style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final l in active)
              ListTile(
                leading: DirectionBadge(l.loan.direction, compact: true),
                title: Text('${s.loanNumber(l.loan.id)} · ${formatPaise(l.originalPrincipalPaise)}'),
                subtitle: Text('${formatDate(l.loan.startDate)} · ${s.rateText(l.loan.terms)}'),
                trailing: MoneyText(l.totalPayablePaise, color: AppColors.forDirection(l.loan.direction)),
                onTap: () => Navigator.pop(ctx, l),
              ),
          ],
        ),
      ),
    );
    if (target != null && context.mounted) await openPaymentForm(context, target.loan.id);
  }
}

/// Lend / Borrow principal, interest and final amount, plus net balance.
class PersonSummaryHeader extends StatelessWidget {
  final PersonSummary summary;
  const PersonSummaryHeader({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final net = summary.netPaise;
    Widget side(String title, Color color, Color soft, SideTotals t) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Metric(s.principalWithCount(t.count), formatPaise(t.principalPaise)),
                const SizedBox(height: 6),
                Metric(s.totalInterest, formatPaise(t.interestPaise)),
                const SizedBox(height: 6),
                Metric(s.finalAmount, formatPaise(t.totalPaise), color: color, emphasize: true),
              ],
            ),
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                side(s.lend, AppColors.lend, AppColors.lendSoft, summary.lend),
                const SizedBox(width: 10),
                side(s.borrow, AppColors.borrow, AppColors.borrowSoft, summary.borrow),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.netBalance, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        net > 0 ? s.personOwesYou : (net < 0 ? s.youOwePerson : s.netSettledUp),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                MoneyText(
                  net,
                  color: AppColors.forNet(net, theme.colorScheme),
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
