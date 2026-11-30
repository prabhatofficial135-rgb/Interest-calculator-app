import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../../domain/interest_engine.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';

/// Add or edit a payment with a live allocation preview.
class PaymentFormScreen extends ConsumerStatefulWidget {
  final int loanId;
  final Payment? payment;
  const PaymentFormScreen({super.key, required this.loanId, this.payment});

  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> {
  late final _amount = TextEditingController(
    text: widget.payment == null ? '' : paiseToInput(widget.payment!.amountPaise),
  );
  late final _note = TextEditingController(text: widget.payment?.note ?? '');
  late LocalDate _date = widget.payment?.date ?? ref.read(todayProvider);
  late AllocationRule _rule = widget.payment?.rule ?? AllocationRule.interestFirst;
  bool _saving = false;
  bool _submitted = false;

  bool get _isEdit => widget.payment != null;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    setState(() => _submitted = true);
    final amount = parseRupeesToPaise(_amount.text);
    if (amount == null || amount <= 0) return;
    setState(() => _saving = true);
    final repo = ref.read(ledgerRepositoryProvider);
    final draft = PaymentDraft(date: _date, amountPaise: amount, rule: _rule, note: _note.text);
    try {
      if (_isEdit) {
        await repo.updatePayment(widget.payment!.id, draft);
      } else {
        await repo.addPayment(widget.loanId, draft);
      }
      if (!mounted) return;
      showSnack(context, _isEdit ? s.paymentUpdatedMsg : s.paymentSavedMsg);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final ok = await confirmDialog(context,
        title: s.deletePayment, message: s.deletePaymentConfirm, confirmLabel: s.delete, destructive: true);
    if (!ok || !mounted) return;
    try {
      await ref.read(ledgerRepositoryProvider).deletePayment(widget.payment!.id);
      if (!mounted) return;
      showSnack(context, s.paymentDeletedMsg);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final view = ref.watch(loanViewProvider(widget.loanId));
    final today = ref.watch(todayProvider);
    if (view == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(s.notFound)));
    }
    final amount = parseRupeesToPaise(_amount.text);

    PaymentEntry? preview;
    Object? previewError;
    if (amount != null && amount > 0) {
      try {
        final others = [
          for (final p in view.payments)
            if (p.id != widget.payment?.id) p.toInput(),
        ];
        preview = LoanEngine.previewPayment(
          view.loan.toInput(),
          others,
          PaymentInput(id: '__preview__', date: _date, amountPaise: amount, rule: _rule),
          today: today.isBefore(_date) ? _date : today,
        );
      } catch (e) {
        previewError = e;
      }
    }
    final r = view.loan.rounding;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? s.editPayment : s.addPayment),
        actions: [
          if (_isEdit)
            IconButton(tooltip: s.deletePayment, onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: DirectionBadge(view.loan.direction),
              title: Text('${view.person.name} · ${s.loanNumber(view.loan.id)}'),
              subtitle: Text(
                  '${s.currentPrincipal}: ${formatPaise(view.principalPaise)} · ${s.interestDue}: ${formatPaise(view.totalInterestPaise)}'),
            ),
            const SizedBox(height: 8),
            AmountField(
              key: const Key('payment-amount'),
              controller: _amount,
              label: s.amount,
              autofocus: !_isEdit,
              errorText: _submitted && (amount == null || amount <= 0) ? s.errAmountRequired : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            DateField(
              label: s.paymentDate,
              value: _date,
              firstDate: view.loan.startDate,
              lastDate: today,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 16),
            Text(s.applyPaymentTo, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final rule in AllocationRule.values)
                  ChoiceChip(
                    key: Key('rule-${rule.code}'),
                    label: Text(s.ruleLabel(rule)),
                    selected: _rule == rule,
                    onSelected: (_) => setState(() => _rule = rule),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _PreviewCard(
              preview: preview,
              error: previewError,
              format: (x) => formatPaise(r.apply(x)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              decoration: InputDecoration(labelText: s.noteOptional),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('payment-save'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_isEdit ? s.saveChanges : s.savePayment),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final PaymentEntry? preview;
  final Object? error;
  final String Function(Rational) format;
  const _PreviewCard({required this.preview, required this.error, required this.format});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final p = preview;
    return Container(
      key: const Key('payment-preview'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.visibility_outlined, size: 18, color: theme.colorScheme.onSecondaryContainer),
              const SizedBox(width: 6),
              Text(s.preview, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          if (p == null)
            Text(error == null ? s.previewEnterAmount : s.error(error!), style: theme.textTheme.bodyMedium)
          else ...[
            Text(
              s.previewLine(format(p.toInterest), format(p.toPrincipal), format(p.pendingAfter)),
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            LabeledValue(s.interestDueOnDate, format(p.pendingBefore)),
            LabeledValue(s.principalAfter, format(p.principalAfter)),
            if (p.isOverpayment) ...[
              const SizedBox(height: 8),
              Container(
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
                      child: Text(s.overpaidBy(format(p.excess)),
                          style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
