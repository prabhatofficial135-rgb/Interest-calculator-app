import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';

import '../domain/date_span.dart';
import '../domain/errors.dart';
import '../domain/models.dart';

/// App strings. English lives in [englishStrings]; other languages provide a
/// map with the same keys (missing keys fall back to English). Placeholders
/// use `{name}` syntax.
class S {
  S(this.locale, this.strings);

  final Locale locale;
  final Map<String, String> strings;

  static final S english = S(const Locale('en'), englishStrings);

  static const LocalizationsDelegate<S> delegate = _SDelegate();
  static const List<Locale> supportedLocales = [Locale('en')];

  static S of(BuildContext context) => Localizations.of<S>(context, S) ?? english;

  String t(String key, [Map<String, Object> args = const {}]) {
    var v = strings[key] ?? englishStrings[key] ?? key;
    for (final arg in args.entries) {
      v = v.replaceAll('{${arg.key}}', '${arg.value}');
    }
    return v;
  }

  String _plural(String key, int n) => t(n == 1 ? '${key}_one' : '${key}_other', {'n': n});

  String get about => t('about');
  String get aboutText => t('aboutText');
  String get activeLoans => t('activeLoans');
  String get addLoanOrPayment => t('addLoanOrPayment');
  String get addPayment => t('addPayment');
  String get addPerson => t('addPerson');
  String get allEvents => t('allEvents');
  String get allPeople => t('allPeople');
  String get amount => t('amount');
  String get anyDate => t('anyDate');
  String get appTitle => t('appTitle');
  String get applyPaymentTo => t('applyPaymentTo');
  String get auditLedger => t('auditLedger');
  String get badgeBorrow => t('badgeBorrow');
  String get badgeLend => t('badgeLend');
  String get balance => t('balance');
  String get borrow => t('borrow');
  String get borrowTook => t('borrowTook');
  String get calcEnterValues => t('calcEnterValues');
  String get call => t('call');
  String get cancel => t('cancel');
  String get cannotOpenApp => t('cannotOpenApp');
  String get chooseLoan => t('chooseLoan');
  String get choosePerson => t('choosePerson');
  String get clear => t('clear');
  String get clearFilters => t('clearFilters');
  String get compound => t('compound');
  String get compoundExemption => t('compoundExemption');
  String get compoundExemptionHint => t('compoundExemptionHint');
  String get compoundingFrequency => t('compoundingFrequency');
  String get currentPeriodInterest => t('currentPeriodInterest');
  String get currentPrincipal => t('currentPrincipal');
  String get defaultInterestType => t('defaultInterestType');
  String get defaultRateMode => t('defaultRateMode');
  String get delete => t('delete');
  String get deleteLoan => t('deleteLoan');
  String get deletePayment => t('deletePayment');
  String get deletePaymentConfirm => t('deletePaymentConfirm');
  String get deletePerson => t('deletePerson');
  String get deletePersonConfirm => t('deletePersonConfirm');
  String get deletedPerson => t('deletedPerson');
  String get duration => t('duration');
  String get editLoan => t('editLoan');
  String get editPayment => t('editPayment');
  String get editPerson => t('editPerson');
  String get elapsedLabel => t('elapsedLabel');
  String get emiCalculator => t('emiCalculator');
  String get errAmountRequired => t('errAmountRequired');
  String get errChoosePerson => t('errChoosePerson');
  String get errInvalidRate => t('errInvalidRate');
  String get errNameRequired => t('errNameRequired');
  String get errStartAfterEnd => t('errStartAfterEnd');
  String get eventType => t('eventType');
  String get existingPerson => t('existingPerson');
  String get filterAll => t('filterAll');
  String get filterBorrow => t('filterBorrow');
  String get filterLend => t('filterLend');
  String get filterSettled => t('filterSettled');
  String get finalAmount => t('finalAmount');
  String get fromDate => t('fromDate');
  String get history => t('history');
  String get interest => t('interest');
  String get interestCalculator => t('interestCalculator');
  String get interestDue => t('interestDue');
  String get interestDueOnDate => t('interestDueOnDate');
  String get interestTypeLabel => t('interestTypeLabel');
  String get language => t('language');
  String get lend => t('lend');
  String get lendGave => t('lendGave');
  String get loanAmount => t('loanAmount');
  String get loanDefaults => t('loanDefaults');
  String get loanDeletedMsg => t('loanDeletedMsg');
  String get loanReopenedMsg => t('loanReopenedMsg');
  String get loanSavedMsg => t('loanSavedMsg');
  String get loanSettledMsg => t('loanSettledMsg');
  String get loanUpdatedMsg => t('loanUpdatedMsg');
  String get monthlyEmi => t('monthlyEmi');
  String get monthsShort => t('monthsShort');
  String get name => t('name');
  String get netBalance => t('netBalance');
  String get netPosition => t('netPosition');
  String get netSettledUp => t('netSettledUp');
  String get netYouPay => t('netYouPay');
  String get netYouReceive => t('netYouReceive');
  String get newBorrowLoan => t('newBorrowLoan');
  String get newBorrowLoanHint => t('newBorrowLoanHint');
  String get newLendLoan => t('newLendLoan');
  String get newLendLoanHint => t('newLendLoanHint');
  String get newLoan => t('newLoan');
  String get newPerson => t('newPerson');
  String get noActiveLoans => t('noActiveLoans');
  String get noHistory => t('noHistory');
  String get noLoansYet => t('noLoansYet');
  String get noLoansYetHint => t('noLoansYetHint');
  String get noMatches => t('noMatches');
  String get noPayments => t('noPayments');
  String get noPeopleYet => t('noPeopleYet');
  String get noPeopleYetHint => t('noPeopleYetHint');
  String get noPhoneHint => t('noPhoneHint');
  String get notFound => t('notFound');
  String get noteOptional => t('noteOptional');
  String get notes => t('notes');
  String get openPersonLedger => t('openPersonLedger');
  String get originalPrincipal => t('originalPrincipal');
  String get paymentDate => t('paymentDate');
  String get paymentDeletedMsg => t('paymentDeletedMsg');
  String get paymentSavedMsg => t('paymentSavedMsg');
  String get paymentUpdatedMsg => t('paymentUpdatedMsg');
  String get payments => t('payments');
  String get pendingInterest => t('pendingInterest');
  String get perHundredPerMonth => t('perHundredPerMonth');
  String get percentPerYear => t('percentPerYear');
  String get person => t('person');
  String get personOwesYou => t('personOwesYou');
  String get phone => t('phone');
  String get preview => t('preview');
  String get previewEnterAmount => t('previewEnterAmount');
  String get principal => t('principal');
  String get principalAfter => t('principalAfter');
  String get principalAmount => t('principalAmount');
  String get rate => t('rate');
  String get rateAnnualLabel => t('rateAnnualLabel');
  String get rateModeAnnualShort => t('rateModeAnnualShort');
  String get rateModeMonthlyShort => t('rateModeMonthlyShort');
  String get rateMonthlyLabel => t('rateMonthlyLabel');
  String get refundable => t('refundable');
  String get reopenExplain => t('reopenExplain');
  String get reopenLoan => t('reopenLoan');
  String get rounding => t('rounding');
  String get save => t('save');
  String get saveChanges => t('saveChanges');
  String get saveLoan => t('saveLoan');
  String get savePayment => t('savePayment');
  String get saveToBook => t('saveToBook');
  String get searchHistory => t('searchHistory');
  String get searchPeople => t('searchPeople');
  String get settleExplain => t('settleExplain');
  String get settleLoan => t('settleLoan');
  String get settled => t('settled');
  String get settledDate => t('settledDate');
  String get settledHint => t('settledHint');
  String get settledLoans => t('settledLoans');
  String get settledUp => t('settledUp');
  String get simple => t('simple');
  String get startDate => t('startDate');
  String get tabBook => t('tabBook');
  String get tabCalculator => t('tabCalculator');
  String get tabHistory => t('tabHistory');
  String get tabHome => t('tabHome');
  String get tabSettings => t('tabSettings');
  String get tenureMonths => t('tenureMonths');
  String get toDate => t('toDate');
  String get today => t('today');
  String get totalAmount => t('totalAmount');
  String get totalBorrowed => t('totalBorrowed');
  String get totalInterest => t('totalInterest');
  String get totalLent => t('totalLent');
  String get totalPayable => t('totalPayable');
  String get totalPaymentLabel => t('totalPaymentLabel');
  String get totalReceivable => t('totalReceivable');
  String get whatsapp => t('whatsapp');
  String get youGet => t('youGet');
  String get youGive => t('youGive');
  String get youOwePerson => t('youOwePerson');

  String afterState(String principal, String pending) =>
      t('afterState', {'principal': principal, 'pending': pending});
  String allocation(String toInterest, String toPrincipal) =>
      t('allocation', {'interest': toInterest, 'principal': toPrincipal});
  String deleteLoanConfirm(int payments) =>
      payments == 0 ? t('deleteLoanConfirm_zero') : _plural('deleteLoanConfirm', payments);
  String elapsed(DateSpan span) => t('elapsedFormat', {
        'y': span.years,
        'yu': t(span.years == 1 ? 'unitYear_one' : 'unitYear_other'),
        'm': span.months,
        'mu': t(span.months == 1 ? 'unitMonth_one' : 'unitMonth_other'),
        'd': span.days,
        'du': t(span.days == 1 ? 'unitDay_one' : 'unitDay_other'),
      });
  String entriesCount(int n) => _plural('entriesCount', n);
  String equivalentAnnual(String rate) => t('equivalentAnnual', {'rate': rate});
  String equivalentMonthly(String rate) => t('equivalentMonthly', {'rate': rate});
  String interestOn(String principal, String interest) =>
      t('interestOn', {'principal': principal, 'interest': interest});
  String loanNumber(int id) => t('loanNumber', {'id': id});
  String loansCount(int n) => _plural('loansCount', n);
  String overpaidBy(String amount) => t('overpaidBy', {'amount': amount});
  String paymentTitle(String date, String amount) => t('paymentTitle', {'date': date, 'amount': amount});
  String periodTitle(int index, String from, String to) => t('periodTitle', {'i': index, 'from': from, 'to': to});
  String previewLine(String toInterest, String toPrincipal, String pendingAfter) =>
      t('previewLine', {'interest': toInterest, 'principal': toPrincipal, 'pending': pendingAfter});
  String principalWithCount(int n) => t('principalWithCount', {'n': n});
  String refundDue(String amount) => t('refundDue', {'amount': amount});
  String settledOn(String date) => t('settledOn', {'date': date});

  /// "₹2 per 100 / month" or "24% per year".
  String rateText(InterestTerms terms) => t(
        terms.rateMode == RateMode.monthlyRupees ? 'rateMonthly' : 'rateAnnual',
        {'rate': terms.rate.toPlainString(4)},
      );

  /// "Simple" or "Compound · Yearly (partial year simple)".
  String termsTypeText(InterestTerms terms) {
    if (terms.type == InterestType.simple) return simple;
    final base = t('compoundWith', {'frequency': frequencyLabel(terms.frequency)});
    return terms.compoundExemption ? '$base${t('exemptSuffix')}' : base;
  }

  String ruleLabel(AllocationRule r) => switch (r) {
        AllocationRule.interestFirst => t('ruleInterestFirst'),
        AllocationRule.principalOnly => t('rulePrincipalOnly'),
        AllocationRule.interestOnly => t('ruleInterestOnly'),
      };

  String frequencyLabel(CompoundFrequency f) => switch (f) {
        CompoundFrequency.yearly => t('freqYearly'),
        CompoundFrequency.halfYearly => t('freqHalfYearly'),
        CompoundFrequency.quarterly => t('freqQuarterly'),
        CompoundFrequency.monthly => t('freqMonthly'),
      };

  String roundingLabel(Rounding r) => switch (r) {
        Rounding.none => t('roundNone'),
        Rounding.rupee => t('roundRupee'),
        Rounding.tenRupees => t('roundTen'),
      };

  String rateModeLabel(RateMode m) => switch (m) {
        RateMode.monthlyRupees => t('rateModeMonthly'),
        RateMode.annualPercent => t('rateModeAnnual'),
      };

  String interestTypeName(InterestType type) => switch (type) {
        InterestType.simple => simple,
        InterestType.compound => compound,
      };

  String txType(TransactionType type) => switch (type) {
        TransactionType.loanCreated => t('txLoanCreated'),
        TransactionType.paymentAdded => t('txPaymentAdded'),
        TransactionType.paymentEdited => t('txPaymentEdited'),
        TransactionType.paymentDeleted => t('txPaymentDeleted'),
        TransactionType.loanEdited => t('txLoanEdited'),
        TransactionType.loanSettled => t('txLoanSettled'),
        TransactionType.loanReopened => t('txLoanReopened'),
        TransactionType.loanDeleted => t('txLoanDeleted'),
      };

  String ledgerError(LedgerError code) => switch (code) {
        LedgerError.nameRequired => t('eNameRequired'),
        LedgerError.amountRequired => t('eAmountRequired'),
        LedgerError.invalidRate => t('eInvalidRate'),
        LedgerError.startAfterToday => t('eStartAfterToday'),
        LedgerError.paymentBeforeStart => t('ePaymentBeforeStart'),
        LedgerError.paymentInFuture => t('ePaymentInFuture'),
        LedgerError.startAfterFirstPayment => t('eStartAfterFirstPayment'),
        LedgerError.loanSettled => t('eLoanSettled'),
        LedgerError.settleBeforeLastPayment => t('eSettleBeforeLastPayment'),
        LedgerError.settleBeforeStart => t('eSettleBeforeStart'),
        LedgerError.settleInFuture => t('eSettleInFuture'),
        LedgerError.personHasLoans => t('ePersonHasLoans'),
        LedgerError.notFound => t('eNotFound'),
        LedgerError.invalidBackup => t('eInvalidBackup'),
      };

  /// User-facing message for any error thrown by repositories or the engine.
  String error(Object e) {
    if (e is LedgerException) return ledgerError(e.code);
    if (e is ArgumentError) return '${e.message}';
    return t('errorGeneric', {'message': e});
  }
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();

  @override
  bool isSupported(Locale locale) => S.supportedLocales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<S> load(Locale locale) => SynchronousFuture<S>(S.english);

  @override
  bool shouldReload(_SDelegate old) => false;
}

/// English strings (source of truth for keys).
const Map<String, String> englishStrings = {
  'about': 'About',
  'aboutText': 'Byaj Book works fully offline. Your data stays on this phone.',
  'activeLoans': 'Active loans',
  'addLoanOrPayment': 'Add loan or payment',
  'addPayment': 'Add payment',
  'addPerson': 'Add person',
  'allEvents': 'All events',
  'allPeople': 'All people',
  'amount': 'Amount',
  'anyDate': 'Any date',
  'appTitle': 'Byaj Book',
  'applyPaymentTo': 'Apply payment to',
  'auditLedger': 'Calculation ledger',
  'badgeBorrow': 'BORROW',
  'badgeLend': 'LEND',
  'balance': 'Balance',
  'borrow': 'Borrow',
  'borrowTook': 'Borrow (took)',
  'calcEnterValues': 'Enter amount, rate and dates to see the result.',
  'call': 'Call',
  'cancel': 'Cancel',
  'cannotOpenApp': 'Could not open the app on this phone.',
  'chooseLoan': 'Choose loan',
  'choosePerson': 'Choose person',
  'clear': 'Clear',
  'clearFilters': 'Clear filters',
  'compound': 'Compound',
  'compoundExemption': 'Compound exemption for partial year',
  'compoundExemptionHint': 'Only completed periods compound; the remaining part uses simple interest.',
  'compoundingFrequency': 'Compounding',
  'currentPeriodInterest': 'Current period interest',
  'currentPrincipal': 'Current principal',
  'defaultInterestType': 'Default interest type',
  'defaultRateMode': 'Default rate mode',
  'delete': 'Delete',
  'deleteLoan': 'Delete loan',
  'deletePayment': 'Delete payment',
  'deletePaymentConfirm': 'Delete this payment? The loan will be recalculated.',
  'deletePerson': 'Delete person',
  'deletePersonConfirm': 'Delete this person? This cannot be undone.',
  'deletedPerson': '(deleted person)',
  'duration': 'Duration',
  'editLoan': 'Edit loan',
  'editPayment': 'Edit payment',
  'editPerson': 'Edit person',
  'elapsedLabel': 'Running for',
  'emiCalculator': 'EMI',
  'errAmountRequired': 'Enter an amount greater than zero',
  'errChoosePerson': 'Choose a person',
  'errInvalidRate': 'Enter a valid rate',
  'errNameRequired': 'Name is required',
  'errStartAfterEnd': 'Start date is after end date',
  'eventType': 'Event type',
  'existingPerson': 'Existing',
  'filterAll': 'All',
  'filterBorrow': 'Borrow',
  'filterLend': 'Lend',
  'filterSettled': 'Settled',
  'finalAmount': 'Final amount',
  'fromDate': 'From',
  'history': 'History',
  'interest': 'Interest',
  'interestCalculator': 'Interest',
  'interestDue': 'Interest due',
  'interestDueOnDate': 'Interest due on that date',
  'interestTypeLabel': 'Type',
  'language': 'Language',
  'lend': 'Lend',
  'lendGave': 'Lend (gave)',
  'loanAmount': 'Loan amount',
  'loanDefaults': 'Loan defaults',
  'loanDeletedMsg': 'Loan deleted',
  'loanReopenedMsg': 'Loan reopened',
  'loanSavedMsg': 'Loan saved',
  'loanSettledMsg': 'Loan settled',
  'loanUpdatedMsg': 'Loan updated',
  'monthlyEmi': 'Monthly EMI',
  'monthsShort': 'months',
  'name': 'Name',
  'netBalance': 'Net balance',
  'netPosition': 'Net position',
  'netSettledUp': 'All settled',
  'netYouPay': 'You have to pay',
  'netYouReceive': 'You will receive',
  'newBorrowLoan': 'New borrow',
  'newBorrowLoanHint': 'Money you took from this person',
  'newLendLoan': 'New lend',
  'newLendLoanHint': 'Money you gave to this person',
  'newLoan': 'New loan',
  'newPerson': 'New person',
  'noActiveLoans': 'No active loans',
  'noHistory': 'No history yet',
  'noLoansYet': 'No loans yet',
  'noLoansYetHint': 'Tap + to record money you gave or took.',
  'noMatches': 'Nothing matches your search',
  'noPayments': 'No payments yet',
  'noPeopleYet': 'No people yet',
  'noPeopleYetHint': 'Tap + to add a person.',
  'noPhoneHint': 'Add a phone number to call or WhatsApp',
  'notFound': 'Not found',
  'noteOptional': 'Note (optional)',
  'notes': 'Notes',
  'openPersonLedger': 'Open person ledger',
  'originalPrincipal': 'Original principal',
  'paymentDate': 'Payment date',
  'paymentDeletedMsg': 'Payment deleted',
  'paymentSavedMsg': 'Payment saved',
  'paymentUpdatedMsg': 'Payment updated',
  'payments': 'Payments',
  'pendingInterest': 'Pending interest',
  'perHundredPerMonth': '₹ / 100 / month',
  'percentPerYear': '% / year',
  'person': 'Person',
  'personOwesYou': 'Owes you',
  'phone': 'Phone',
  'preview': 'Preview',
  'previewEnterAmount': 'Enter an amount to see how it will be applied.',
  'principal': 'Principal',
  'principalAfter': 'Principal after',
  'principalAmount': 'Principal amount',
  'rate': 'Rate',
  'rateAnnualLabel': 'Annual interest rate',
  'rateModeAnnualShort': '% per year',
  'rateModeMonthlyShort': '₹ per 100 / month',
  'rateMonthlyLabel': 'Rate (₹ per ₹100 per month)',
  'refundable': 'Refundable to borrower',
  'reopenExplain': 'Interest will start accruing again up to today.',
  'reopenLoan': 'Reopen loan',
  'rounding': 'Rounding',
  'save': 'Save',
  'saveChanges': 'Save changes',
  'saveLoan': 'Save loan',
  'savePayment': 'Save payment',
  'saveToBook': 'Save to Book',
  'searchHistory': 'Search by name or amount',
  'searchPeople': 'Search people',
  'settleExplain': 'Interest stops on the settle date and the loan moves to Settled.',
  'settleLoan': 'Settle loan',
  'settled': 'Settled',
  'settledDate': 'Settled date',
  'settledHint': 'This loan is settled. Reopen it to add or edit payments.',
  'settledLoans': 'Settled loans',
  'settledUp': 'Settled',
  'simple': 'Simple',
  'startDate': 'Start date',
  'tabBook': 'Book',
  'tabCalculator': 'Calculator',
  'tabHistory': 'History',
  'tabHome': 'Home',
  'tabSettings': 'Settings',
  'tenureMonths': 'Tenure',
  'toDate': 'To',
  'today': 'Today',
  'totalAmount': 'Total amount',
  'totalBorrowed': 'Borrowed',
  'totalInterest': 'Total interest',
  'totalLent': 'Lent',
  'totalPayable': 'Total payable',
  'totalPaymentLabel': 'Total payment',
  'totalReceivable': 'Total receivable',
  'whatsapp': 'WhatsApp',
  'youGet': 'You get',
  'youGive': 'You give',
  'youOwePerson': 'You owe',
  'afterState': 'Principal {principal} · Pending {pending}',
  'allocation': '{interest} to interest, {principal} to principal',
  'deleteLoanConfirm_zero': 'Delete this loan? This cannot be undone.',
  'deleteLoanConfirm_one': 'Delete this loan and its 1 payment? This cannot be undone.',
  'deleteLoanConfirm_other': 'Delete this loan and its {n} payments? This cannot be undone.',
  'elapsedFormat': '{y} {yu} {m} {mu} {d} {du}',
  'unitYear_one': 'yr',
  'unitYear_other': 'yrs',
  'unitMonth_one': 'mth',
  'unitMonth_other': 'mths',
  'unitDay_one': 'day',
  'unitDay_other': 'days',
  'entriesCount_one': '1 entry',
  'entriesCount_other': '{n} entries',
  'equivalentAnnual': '= {rate}% per year',
  'equivalentMonthly': '= ₹{rate} per 100 per month',
  'interestOn': 'Interest on {principal}: {interest}',
  'loanNumber': 'Loan #{id}',
  'loansCount_one': '1 loan',
  'loansCount_other': '{n} loans',
  'overpaidBy': 'Overpaid by {amount} — refundable',
  'paymentTitle': 'Payment {amount} on {date}',
  'periodTitle': 'Period {i}: {from} → {to}',
  'previewLine': '{interest} to interest, {principal} to principal, pending after {pending}',
  'principalWithCount': 'Principal ({n})',
  'rateMonthly': '₹{rate} per 100 / month',
  'rateAnnual': '{rate}% per year',
  'refundDue': 'Refund due: {amount}',
  'settledOn': 'Settled on {date}',
  'compoundWith': 'Compound · {frequency}',
  'exemptSuffix': ' (partial year simple)',
  'ruleInterestFirst': 'Interest first',
  'rulePrincipalOnly': 'Principal only',
  'ruleInterestOnly': 'Interest only',
  'freqYearly': 'Yearly',
  'freqHalfYearly': 'Half-yearly',
  'freqQuarterly': 'Quarterly',
  'freqMonthly': 'Monthly',
  'roundNone': 'No rounding (paise)',
  'roundRupee': 'Nearest ₹1',
  'roundTen': 'Nearest ₹10',
  'rateModeMonthly': '₹ per ₹100 per month',
  'rateModeAnnual': 'Annual %',
  'txLoanCreated': 'Loan created',
  'txPaymentAdded': 'Payment added',
  'txPaymentEdited': 'Payment edited',
  'txPaymentDeleted': 'Payment deleted',
  'txLoanEdited': 'Loan edited',
  'txLoanSettled': 'Loan settled',
  'txLoanReopened': 'Loan reopened',
  'txLoanDeleted': 'Loan deleted',
  'errorGeneric': 'Something went wrong: {message}',
  'eNameRequired': 'Name is required',
  'eAmountRequired': 'Enter an amount greater than zero',
  'eInvalidRate': 'Enter a valid rate',
  'eStartAfterToday': 'Start date cannot be in the future',
  'ePaymentBeforeStart': 'Payment date is before the loan start date',
  'ePaymentInFuture': 'Payment date cannot be in the future',
  'eStartAfterFirstPayment': 'Start date cannot be after the first payment',
  'eLoanSettled': 'This loan is settled. Reopen it first.',
  'eSettleBeforeLastPayment': 'Settle date cannot be before the last payment',
  'eSettleBeforeStart': 'Date cannot be before the loan start date',
  'eSettleInFuture': 'Settle date cannot be in the future',
  'ePersonHasLoans': 'Delete this person\'s loans first',
  'eNotFound': 'Record not found',
  'eInvalidBackup': 'This is not a valid Byaj Book backup',
};
