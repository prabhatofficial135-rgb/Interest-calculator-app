import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../domain/entities.dart';
import '../../domain/history_filter.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../navigation.dart';
import 'history_tile.dart';

/// Global transaction history (newest first) with filters and search.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _search = TextEditingController();
  HistoryFilter _filter = const HistoryFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _nameOf(int personId) {
    final p = ref.read(ledgerViewProvider).value?.personById[personId];
    return p?.name ?? S.of(context).deletedPerson;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final logsAsync = ref.watch(logsProvider);
    final ledger = ref.watch(ledgerViewProvider).value;
    final persons = ledger?.persons ?? const <Person>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.tabHistory),
        actions: const [
          // M6: CSV / PDF export actions
        ],
      ),
      body: logsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(s.error(e))),
        data: (logs) {
          final filtered = _filter.apply(logs, _nameOf);
          return PageBody(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: s.searchHistory,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _filter = _filter.copyWith(query: v)),
                  ),
                ),
                SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    children: [
                      _FilterChipButton(
                        icon: Icons.person_outline,
                        label: _filter.personId == null ? s.allPeople : _nameOf(_filter.personId!),
                        active: _filter.personId != null,
                        onTap: () async {
                          final picked = await showDialog<int>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                              title: Text(s.person),
                              children: [
                                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, -1), child: Text(s.allPeople)),
                                for (final p in persons)
                                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, p.id), child: Text(p.name)),
                              ],
                            ),
                          );
                          if (picked == null) return;
                          setState(() => _filter = _filter.copyWith(personId: () => picked == -1 ? null : picked));
                        },
                      ),
                      for (final d in LoanDirection.values)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: FilterChip(
                            label: Text(d == LoanDirection.lend ? s.lend : s.borrow),
                            selected: _filter.direction == d,
                            onSelected: (sel) => setState(() => _filter = _filter.copyWith(direction: () => sel ? d : null)),
                          ),
                        ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        icon: Icons.category_outlined,
                        label: _filter.type == null ? s.allEvents : s.txType(_filter.type!),
                        active: _filter.type != null,
                        onTap: () async {
                          final picked = await showDialog<String>(
                            context: context,
                            builder: (ctx) => SimpleDialog(
                              title: Text(s.eventType),
                              children: [
                                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: Text(s.allEvents)),
                                for (final t in TransactionType.values)
                                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx, t.code), child: Text(s.txType(t))),
                              ],
                            ),
                          );
                          if (picked == null) return;
                          setState(() => _filter = _filter.copyWith(
                              type: () => picked.isEmpty ? null : TransactionType.fromCode(picked)));
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        icon: Icons.date_range_outlined,
                        label: _filter.from == null
                            ? s.anyDate
                            : '${formatDate(_filter.from!)} – ${formatDate(_filter.to ?? _filter.from!)}',
                        active: _filter.from != null,
                        onTap: () async {
                          final today = ref.read(todayProvider);
                          final range = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: today.toDateTime(),
                            initialDateRange: _filter.from == null
                                ? null
                                : DateTimeRange(start: _filter.from!.toDateTime(), end: (_filter.to ?? today).toDateTime()),
                          );
                          if (range == null) return;
                          setState(() => _filter = _filter.copyWith(
                                from: () => LocalDate.fromDateTime(range.start),
                                to: () => LocalDate.fromDateTime(range.end),
                              ));
                        },
                      ),
                      if (!_filter.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ActionChip(
                            avatar: const Icon(Icons.filter_alt_off_outlined, size: 18),
                            label: Text(s.clearFilters),
                            onPressed: () => setState(() {
                              _search.clear();
                              _filter = const HistoryFilter();
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(s.entriesCount(filtered.length), style: Theme.of(context).textTheme.labelMedium),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? ListView(children: [
                          EmptyState(
                            icon: Icons.history,
                            title: logs.isEmpty ? s.noHistory : s.noMatches,
                          ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final e = filtered[i];
                            final loanExists = e.loanId != null && ledger?.loanById[e.loanId] != null;
                            return HistoryTile(
                              entry: e,
                              personName: _nameOf(e.personId),
                              onTap: loanExists ? () => openLoan(context, e.loanId!) : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _FilterChipButton({required this.icon, required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InputChip(
      avatar: Icon(icon, size: 18),
      label: Text(label, overflow: TextOverflow.ellipsis),
      selected: active,
      showCheckmark: false,
      onPressed: onTap,
    );
  }
}
