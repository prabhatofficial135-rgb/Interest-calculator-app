import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/entities.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../domain/rational.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';

/// Create or edit a loan. Pops with the loan id after saving.
class LoanFormScreen extends ConsumerStatefulWidget {
  final int? personId;
  final LoanDirection? direction;
  final LoanDraft? prefill;
  final int? loanId;
  const LoanFormScreen({super.key, this.personId, this.direction, this.prefill, this.loanId});

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends ConsumerState<LoanFormScreen> {
  final _principal = TextEditingController();
  final _rate = TextEditingController();
  final _notes = TextEditingController();
  final _newName = TextEditingController();
  final _newPhone = TextEditingController();

  int? _personId;
  bool _newPerson = false;
  LoanDirection _direction = LoanDirection.lend;
  late LocalDate _start;
  RateMode _rateMode = RateMode.monthlyRupees;
  InterestType _type = InterestType.simple;
  CompoundFrequency _frequency = CompoundFrequency.yearly;
  bool _exemption = false;
  Rounding _rounding = Rounding.none;
  bool _initialized = false;
  bool _saving = false;
  bool _submitted = false;

  bool get _isEdit => widget.loanId != null;
  bool get _fixedPerson => widget.personId != null || _isEdit;

  @override
  void dispose() {
    _principal.dispose();
    _rate.dispose();
    _notes.dispose();
    _newName.dispose();
    _newPhone.dispose();
    super.dispose();
  }

  void _initFrom(AppSettingsData settings) {
    if (_initialized) return;
    _initialized = true;
    _start = ref.read(todayProvider);
    _rateMode = settings.defaultRateMode;
    _type = settings.defaultInterestType;
    _frequency = settings.defaultCompoundFrequency;
    _exemption = settings.defaultCompoundExemption;
    _rounding = settings.defaultRounding;
    _rate.text = _rateMode == RateMode.monthlyRupees ? '2' : '24';
    _personId = widget.personId;
    _direction = widget.direction ?? LoanDirection.lend;

    LoanDraft? d = widget.prefill;
    if (_isEdit) {
      final v = ref.read(loanViewProvider(widget.loanId!));
      if (v != null) d = LoanDraft.fromLoan(v.loan);
    }
    if (d != null) {
      if (d.personId > 0) _personId = d.personId;
      _direction = widget.direction ?? d.direction;
      if (d.originalPrincipalPaise > 0) _principal.text = paiseToInput(d.originalPrincipalPaise);
      _start = d.startDate;
      _rateMode = d.rateMode;
      _rate.text = d.rate.toPlainString();
      _type = d.interestType;
      _frequency = d.compoundFrequency;
      _exemption = d.compoundExemption;
      _rounding = d.rounding;
      _notes.text = d.notes;
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    setState(() => _submitted = true);
    final principal = parseRupeesToPaise(_principal.text);
    final rate = parseRate(_rate.text);
    if (principal == null || principal <= 0 || rate == null) return;
    final persons = ref.read(ledgerViewProvider).value?.persons ?? const <Person>[];
    final useNewPerson = !_fixedPerson && (_newPerson || persons.isEmpty);
    if (useNewPerson ? _newName.text.trim().isEmpty : _personId == null) return;

    setState(() => _saving = true);
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      var personId = _personId;
      if (useNewPerson) {
        personId = await repo.addPerson(name: _newName.text, phone: _newPhone.text);
      }
      final draft = LoanDraft(
        personId: personId!,
        direction: _direction,
        originalPrincipalPaise: principal,
        startDate: _start,
        rate: rate,
        rateMode: _rateMode,
        interestType: _type,
        compoundFrequency: _frequency,
        compoundExemption: _exemption,
        rounding: _rounding,
        notes: _notes.text,
      );
      int id;
      if (_isEdit) {
        id = widget.loanId!;
        await repo.updateLoan(id, draft);
      } else {
        id = await repo.createLoan(draft);
      }
      if (!mounted) return;
      showSnack(context, _isEdit ? s.loanUpdatedMsg : s.loanSavedMsg);
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = ref.watch(currentSettingsProvider);
    _initFrom(settings);
    final ledger = ref.watch(ledgerViewProvider).value;
    final persons = ledger?.persons ?? const <Person>[];
    final today = ref.watch(todayProvider);
    final fixedPerson = _fixedPerson;
    final principalPaise = parseRupeesToPaise(_principal.text);
    final rate = parseRate(_rate.text);

    final personName = _personId == null ? null : ledger?.personById[_personId]?.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? s.editLoan : s.newLoan),
        actions: [
          TextButton(
            key: const Key('loan-save'),
            onPressed: _saving ? null : _save,
            child: Text(s.save),
          ),
        ],
      ),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // Person
            if (fixedPerson)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: PersonAvatar(personName ?? '?'),
                title: Text(personName ?? ''),
                subtitle: Text(s.person),
              )
            else ...[
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(s.existingPerson), icon: const Icon(Icons.people_outline)),
                  ButtonSegment(value: true, label: Text(s.newPerson), icon: const Icon(Icons.person_add_alt)),
                ],
                selected: {_newPerson || persons.isEmpty},
                onSelectionChanged: (v) => setState(() => _newPerson = v.first),
              ),
              const SizedBox(height: 12),
              if (_newPerson || persons.isEmpty) ...[
                TextField(
                  key: const Key('loan-new-person-name'),
                  controller: _newName,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.name,
                    errorText: _submitted && _newName.text.trim().isEmpty ? s.errNameRequired : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _newPhone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: s.phone),
                ),
              ] else
                InputDecorator(
                  decoration: InputDecoration(
                    labelText: s.person,
                    errorText: _submitted && _personId == null ? s.errChoosePerson : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      key: const Key('loan-person'),
                      isExpanded: true,
                      value: persons.any((p) => p.id == _personId) ? _personId : null,
                      hint: Text(s.choosePerson),
                      items: [
                        for (final p in persons)
                          DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _personId = v),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            // Direction
            SegmentedButton<LoanDirection>(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (!states.contains(WidgetState.selected)) return null;
                  return AppColors.softForDirection(_direction);
                }),
              ),
              segments: [
                ButtonSegment(
                  value: LoanDirection.lend,
                  icon: const Icon(Icons.arrow_upward, color: AppColors.lend),
                  label: Text(s.lendGave),
                ),
                ButtonSegment(
                  value: LoanDirection.borrow,
                  icon: const Icon(Icons.arrow_downward, color: AppColors.borrow),
                  label: Text(s.borrowTook),
                ),
              ],
              selected: {_direction},
              onSelectionChanged: (v) => setState(() => _direction = v.first),
            ),
            const SizedBox(height: 16),
            AmountField(
              key: const Key('loan-principal'),
              controller: _principal,
              label: s.principalAmount,
              errorText: _submitted && (principalPaise == null || principalPaise <= 0) ? s.errAmountRequired : null,
              onChanged: (_) => setState(() {}),
            ),
            if (principalPaise != null && principalPaise > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 12),
                child: Text(formatPaise(principalPaise), style: Theme.of(context).textTheme.bodySmall),
              ),
            const SizedBox(height: 16),
            DateField(
              label: s.startDate,
              value: _start,
              firstDate: LocalDate(1950, 1, 1),
              lastDate: today,
              onChanged: (d) => setState(() => _start = d),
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
              key: const Key('loan-rate'),
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _rateMode == RateMode.monthlyRupees ? s.rateMonthlyLabel : s.rateAnnualLabel,
                suffixText: _rateMode == RateMode.monthlyRupees ? s.perHundredPerMonth : s.percentPerYear,
                errorText: _submitted && rate == null ? s.errInvalidRate : null,
                helperText: rate == null
                    ? null
                    : (_rateMode == RateMode.monthlyRupees
                        ? s.equivalentAnnual((rate * Rational.fromInt(12)).toPlainString(4))
                        : s.equivalentMonthly((rate / Rational.fromInt(12)).toPlainString(4))),
              ),
              onChanged: (_) => setState(() {}),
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
              const SizedBox(height: 8),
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
            const SizedBox(height: 8),
            ChoiceTile<Rounding>(
              title: s.rounding,
              value: _rounding,
              options: Rounding.values,
              labelOf: s.roundingLabel,
              onChanged: (v) => setState(() => _rounding = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: s.notes),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('loan-save-bottom'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_isEdit ? s.saveChanges : s.saveLoan),
            ),
          ],
        ),
      ),
    );
  }
}
