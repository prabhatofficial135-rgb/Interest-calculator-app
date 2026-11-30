import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/ledger_view.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../loan/loan_card.dart';
import '../navigation.dart';

enum HomeFilter { all, lend, borrow, settled }

/// Home: summary cards, people search and All / Lend / Borrow / Settled tabs.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _search = TextEditingController();
  HomeFilter _filter = HomeFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<LoanView> _filtered(LedgerView v) {
    final q = _search.text.trim().toLowerCase();
    return v.loans.where((l) {
      final matchesFilter = switch (_filter) {
        HomeFilter.all => !l.isSettled,
        HomeFilter.lend => !l.isSettled && l.isLend,
        HomeFilter.borrow => !l.isSettled && !l.isLend,
        HomeFilter.settled => l.isSettled,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return l.person.name.toLowerCase().contains(q) || l.person.phone.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ledger = ref.watch(ledgerViewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.appTitle)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'home-fab',
        onPressed: () async {
          final id = await openLoanForm(context);
          if (id != null && context.mounted) await openLoan(context, id);
        },
        icon: const Icon(Icons.add),
        label: Text(s.newLoan),
      ),
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(s.error(e))),
        data: (v) {
          final loans = _filtered(v);
          return PageBody(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                SummaryCards(view: v),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    hintText: s.searchPeople,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: s.clear,
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in HomeFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(switch (f) {
                              HomeFilter.all => s.filterAll,
                              HomeFilter.lend => s.filterLend,
                              HomeFilter.borrow => s.filterBorrow,
                              HomeFilter.settled => s.filterSettled,
                            }),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (loans.isEmpty)
                  EmptyState(
                    icon: v.loans.isEmpty ? Icons.menu_book_outlined : Icons.search_off,
                    title: v.loans.isEmpty ? s.noLoansYet : s.noMatches,
                    message: v.loans.isEmpty ? s.noLoansYetHint : null,
                  )
                else
                  for (final l in loans)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: LoanCard(view: l, onTap: () => openLoan(context, l.loan.id)),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Total Lent, Total Borrowed and Net Position.
class SummaryCards extends StatelessWidget {
  final LedgerView view;
  const SummaryCards({super.key, required this.view});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final net = view.netPaise;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _SideCard(
                title: s.totalLent,
                icon: Icons.arrow_upward,
                color: AppColors.lend,
                soft: AppColors.lendSoft,
                totals: view.lend,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SideCard(
                title: s.totalBorrowed,
                icon: Icons.arrow_downward,
                color: AppColors.borrow,
                soft: AppColors.borrowSoft,
                totals: view.borrow,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined, color: AppColors.forNet(net, scheme)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.netPosition, style: Theme.of(context).textTheme.titleSmall),
                      Text(
                        net > 0 ? s.netYouReceive : (net < 0 ? s.netYouPay : s.netSettledUp),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: MoneyText(
                    net,
                    scaleDown: true,
                    color: AppColors.forNet(net, scheme),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SideCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Color soft;
  final SideTotals totals;
  const _SideCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.soft,
    required this.totals,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MoneyText(
            totals.totalPaise,
            scaleDown: true,
            color: color,
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Metric(s.principal, _f(totals.principalPaise)),
          const SizedBox(height: 4),
          Metric(s.interest, _f(totals.interestPaise)),
          const SizedBox(height: 4),
          Text(s.loansCount(totals.count), style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }

  static String _f(int paise) => formatPaise(paise);
}
