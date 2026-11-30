import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/ledger_view.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';
import '../navigation.dart';
import 'person_form.dart';

/// Book: list of people with active principal, interest and net total.
class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({super.key});

  @override
  ConsumerState<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends ConsumerState<BookScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ledger = ref.watch(ledgerViewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.tabBook)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'book-fab',
        onPressed: () async {
          final id = await showPersonForm(context);
          if (id != null && context.mounted) await openPerson(context, id);
        },
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(s.addPerson),
      ),
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(s.error(e))),
        data: (v) {
          final q = _search.text.trim().toLowerCase();
          final people = v.persons
              .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.phone.contains(q))
              .map((p) => v.personSummaries[p.id]!)
              .toList();
          return PageBody(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                TextField(
                  controller: _search,
                  decoration: InputDecoration(hintText: s.searchPeople, prefixIcon: const Icon(Icons.search)),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                if (people.isEmpty)
                  EmptyState(
                    icon: Icons.people_outline,
                    title: v.persons.isEmpty ? s.noPeopleYet : s.noMatches,
                    message: v.persons.isEmpty ? s.noPeopleYetHint : null,
                  )
                else
                  for (final p in people)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PersonTile(summary: p, onTap: () => openPerson(context, p.person.id)),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class PersonTile extends StatelessWidget {
  final PersonSummary summary;
  final VoidCallback onTap;
  const PersonTile({super.key, required this.summary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final net = summary.netPaise;
    final netColor = AppColors.forNet(net, theme.colorScheme);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PersonAvatar(summary.person.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary.person.name,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      '${s.principal}: ${formatPaise(summary.activePrincipalPaise)}',
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${s.interest}: ${formatPaise(summary.activeInterestPaise)}',
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(net.abs(),
                      color: netColor,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  Text(
                    net > 0 ? s.youGet : (net < 0 ? s.youGive : s.settledUp),
                    style: theme.textTheme.labelSmall?.copyWith(color: netColor),
                  ),
                  Text(s.loansCount(summary.activeCount), style: theme.textTheme.labelSmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
