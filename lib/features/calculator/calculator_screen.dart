import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../domain/date_span.dart';
import '../../domain/emi.dart';
import '../../domain/entities.dart';
import '../../domain/interest_engine.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../navigation.dart';

/// Simple / compound interest and EMI calculator with "Save to Book".
class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.tabCalculator),
          bottom: TabBar(tabs: [Tab(text: s.interestCalculator), Tab(text: s.emiCalculator)]),
        ),
        body: const TabBarView(children: [InterestCalculatorTab(), EmiCalculatorTab()]),
      ),
    );
  }
}

class InterestCalculatorTab extends ConsumerStatefulWidget {
  const InterestCalculatorTab({super.key});

  @override
  ConsumerState<InterestCalculatorTab> createState() => _InterestCalculatorTabState();
}

class _InterestCalculatorTabState extends ConsumerState<InterestCalculatorTab> with AutomaticKeepAliveClientMixin {
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '2');
  late LocalDate _start = ref.read(todayProvider).addMonths(-12);
  late LocalDate _end = ref.read(todayProvider);
  RateMode _rateMode = RateMode.monthlyRupees;
  InterestType _type = InterestType.simple;
  CompoundFrequency _frequency = CompoundFrequency.yearly;
  bool _exemption = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _principal.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = S.of(context);
    final principal = parseRupeesToPaise(_principal.text);
    final rate = parseRate(_rate.text);
    final today = ref.watch(todayProvider);

    Rational? interest;
    DateSpan? span;
    String? problem;
    if (principal != null && principal > 0 && rate != null) {
      if (_start.isAfter(_end)) {
        problem = s.errStartAfterEnd;
      } else {
        final terms = InterestTerms(
          rate: rate,
          rateMode: _rateMode,
          type: _type,
          frequency: _frequency,
          compoundExemption: _exemption,
        );
        span = DateSpan.between(_start, _end);
        interest = InterestCalculator.forPeriod(Rational.fromInt(principal), terms, _start, _end);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        AmountField(
          key: const Key('calc-principal'),
          controller: _principal,
          label: s.principalAmount,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        SegmentedButton<RateMode>(
          segments: [
            ButtonSegment(value: RateMode.monthlyRupees, label: Text(s.rateModeMonthlyShort)),
            ButtonSegment(value: RateMode.annualPercent, label: Text(s.rateModeAnnualShort)),
          ],
          selected: {_rateMode},
          onSelectionChanged: (v) => setState(() => _rateMode = v.first),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('calc-rate'),
          controller: _rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _rateMode == RateMode.monthlyRupees ? s.rateMonthlyLabel : s.rateAnnualLabel,
            suffixText: _rateMode == RateMode.monthlyRupees ? s.perHundredPerMonth : s.percentPerYear,
            errorText: _rate.text.isNotEmpty && rate == null ? s.errInvalidRate : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DateField(
                label: s.fromDate,
                value: _start,
                firstDate: LocalDate(1950, 1, 1),
                lastDate: LocalDate(2100, 12, 31),
                onChanged: (d) => setState(() => _start = d),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DateField(
                label: s.toDate,
                value: _end,
                firstDate: LocalDate(1950, 1, 1),
                lastDate: LocalDate(2100, 12, 31),
                onChanged: (d) => setState(() => _end = d),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SegmentedButton<InterestType>(
          segments: [
            ButtonSegment(value: InterestType.simple, label: Text(s.simple)),
            ButtonSegment(value: InterestType.compound, label: Text(s.compound)),
          ],
          selected: {_type},
          onSelectionChanged: (v) => setState(() => _type = v.first),
        ),
        if (_type == InterestType.compound) ...[
          ChoiceTile<CompoundFrequency>(
            title: s.compoundingFrequency,
            value: _frequency,
            options: CompoundFrequency.values,
            labelOf: s.frequencyLabel,
            onChanged: (v) => setState(() => _frequency = v),
          ),
          SwitchListTile(
            title: Text(s.compoundExemption),
            subtitle: Text(s.compoundExemptionHint),
            value: _exemption,
            onChanged: (v) => setState(() => _exemption = v),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          key: const Key('calc-result'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: interest == null
                ? Text(problem ?? s.calcEnterValues)
                : Column(
                    children: [
                      LabeledValue(s.duration, s.elapsed(span!)),
                      LabeledValue(s.principal, formatPaise(principal!)),
                      LabeledValue(s.interest, formatPaise(Rounding.none.apply(interest))),
                      const Divider(),
                      LabeledValue(s.totalAmount, formatPaise(Rounding.none.apply(interest + Rational.fromInt(principal))),
                          bold: true),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('calc-save'),
          onPressed: principal == null || principal <= 0 || rate == null
              ? null
              : () => openLoanForm(
                    context,
                    prefill: LoanDraft(
                      personId: 0,
                      direction: LoanDirection.lend,
                      originalPrincipalPaise: principal,
                      startDate: _start.isAfter(today) ? today : _start,
                      rate: rate,
                      rateMode: _rateMode,
                      interestType: _type,
                      compoundFrequency: _frequency,
                      compoundExemption: _exemption,
                      rounding: ref.read(currentSettingsProvider).defaultRounding,
                    ),
                  ),
          icon: const Icon(Icons.save_alt),
          label: Text(s.saveToBook),
        ),
      ],
    );
  }
}

class EmiCalculatorTab extends ConsumerStatefulWidget {
  const EmiCalculatorTab({super.key});

  @override
  ConsumerState<EmiCalculatorTab> createState() => _EmiCalculatorTabState();
}

class _EmiCalculatorTabState extends ConsumerState<EmiCalculatorTab> with AutomaticKeepAliveClientMixin {
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '12');
  final _months = TextEditingController(text: '12');
  RateMode _rateMode = RateMode.annualPercent;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _principal.dispose();
    _rate.dispose();
    _months.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = S.of(context);
    final principal = parseRupeesToPaise(_principal.text);
    final rate = parseRate(_rate.text);
    final months = int.tryParse(_months.text.trim());
    EmiResult? result;
    if (principal != null && principal > 0 && rate != null && months != null && months > 0 && months <= 1200) {
      final monthly = _rateMode == RateMode.monthlyRupees ? rate : rate / Rational.fromInt(12);
      result = calculateEmi(principal: Rational.fromInt(principal), monthlyRatePercent: monthly, months: months);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        AmountField(
          key: const Key('emi-principal'),
          controller: _principal,
          label: s.loanAmount,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        SegmentedButton<RateMode>(
          segments: [
            ButtonSegment(value: RateMode.monthlyRupees, label: Text(s.rateModeMonthlyShort)),
            ButtonSegment(value: RateMode.annualPercent, label: Text(s.rateModeAnnualShort)),
          ],
          selected: {_rateMode},
          onSelectionChanged: (v) => setState(() => _rateMode = v.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _rateMode == RateMode.monthlyRupees ? s.rateMonthlyLabel : s.rateAnnualLabel,
            suffixText: _rateMode == RateMode.monthlyRupees ? s.perHundredPerMonth : s.percentPerYear,
            errorText: _rate.text.isNotEmpty && rate == null ? s.errInvalidRate : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('emi-months'),
          controller: _months,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s.tenureMonths, suffixText: s.monthsShort),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Card(
          key: const Key('emi-result'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: result == null
                ? Text(s.calcEnterValues)
                : Column(
                    children: [
                      LabeledValue(s.monthlyEmi, formatPaise(Rounding.none.apply(result.emi)), bold: true),
                      LabeledValue(s.totalInterest, formatPaise(Rounding.none.apply(result.totalInterest))),
                      LabeledValue(s.totalPaymentLabel, formatPaise(Rounding.none.apply(result.totalPayment))),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: principal == null || principal <= 0 || rate == null
              ? null
              : () => openLoanForm(
                    context,
                    prefill: LoanDraft(
                      personId: 0,
                      direction: LoanDirection.lend,
                      originalPrincipalPaise: principal,
                      startDate: ref.read(todayProvider),
                      rate: rate,
                      rateMode: _rateMode,
                      rounding: ref.read(currentSettingsProvider).defaultRounding,
                    ),
                  ),
          icon: const Icon(Icons.save_alt),
          label: Text(s.saveToBook),
        ),
      ],
    );
  }
}
