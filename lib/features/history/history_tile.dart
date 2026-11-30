import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/entities.dart';
import '../../domain/models.dart';
import '../common/widgets.dart';

IconData iconForType(TransactionType t) => switch (t) {
      TransactionType.loanCreated => Icons.add_card,
      TransactionType.paymentAdded => Icons.payments_outlined,
      TransactionType.paymentEdited => Icons.edit_note,
      TransactionType.paymentDeleted => Icons.delete_outline,
      TransactionType.loanEdited => Icons.edit_outlined,
      TransactionType.loanSettled => Icons.task_alt,
      TransactionType.loanReopened => Icons.replay,
      TransactionType.loanDeleted => Icons.delete_forever_outlined,
    };

/// One TransactionLog row: date, person, loan, type, amount and the
/// principal / pending interest after the event.
class HistoryTile extends StatelessWidget {
  final LogEntry entry;
  final String personName;
  final bool showPerson;
  final VoidCallback? onTap;
  const HistoryTile({
    super.key,
    required this.entry,
    required this.personName,
    this.showPerson = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final dirColor = entry.direction == null ? theme.colorScheme.primary : AppColors.forDirection(entry.direction!);
    final after = entry.principalAfterPaise == null
        ? null
        : s.afterState(formatPaise(entry.principalAfterPaise!), formatPaise(entry.pendingAfterPaise ?? 0));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: dirColor.withValues(alpha: 0.12),
              foregroundColor: dirColor,
              child: Icon(iconForType(entry.type), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          showPerson ? '${s.txType(entry.type)} · $personName' : s.txType(entry.type),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (entry.amountPaise != null)
                        Text(
                          formatPaise(entry.amountPaise!),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: dirColor),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(formatDateTime(entry.timestamp), style: theme.textTheme.bodySmall),
                      if (entry.loanId != null) Text('· ${s.loanNumber(entry.loanId!)}', style: theme.textTheme.bodySmall),
                      if (entry.direction != null) DirectionBadge(entry.direction!, compact: true),
                    ],
                  ),
                  if (after != null) ...[
                    const SizedBox(height: 2),
                    Text(after, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                  if (entry.note.isNotEmpty)
                    Text(entry.note,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
