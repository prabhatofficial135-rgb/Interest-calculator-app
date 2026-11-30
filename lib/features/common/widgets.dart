import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../domain/local_date.dart';
import '../../domain/models.dart';

/// Green ↑ LEND / red ↓ BORROW badge.
class DirectionBadge extends StatelessWidget {
  final LoanDirection direction;
  final bool compact;
  const DirectionBadge(this.direction, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.forDirection(direction);
    final isLend = direction == LoanDirection.lend;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: compact ? 2 : 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isLend ? Icons.arrow_upward : Icons.arrow_downward, size: compact ? 14 : 16, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            isLend ? s.badgeLend : s.badgeBorrow,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 11 : 12,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Formatted rupee amount from integer paise.
class MoneyText extends StatelessWidget {
  final int paise;
  final TextStyle? style;
  final Color? color;
  final bool scaleDown;
  const MoneyText(this.paise, {super.key, this.style, this.color, this.scaleDown = false});

  @override
  Widget build(BuildContext context) {
    final text = Text(
      formatPaise(paise),
      style: (style ?? const TextStyle()).copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]),
      maxLines: 1,
      softWrap: false,
    );
    if (!scaleDown) return text;
    return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text);
  }
}

/// Label on the left, value on the right.
class LabeledValue extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? color;
  const LabeledValue(this.label, this.value, {super.key, this.bold = false, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = bold
        ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: color)
        : theme.textTheme.bodyMedium?.copyWith(color: color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: bold ? style : theme.textTheme.bodyMedium)),
          const SizedBox(width: 12),
          Text(value, style: style, textAlign: TextAlign.end),
        ],
      ),
    );
  }
}

/// Small caption + value, used in loan cards and summaries.
class Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool emphasize;
  const Metric(this.label, this.value, {super.key, this.color, this.emphasize = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: (emphasize ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium)?.copyWith(
              color: color,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: theme.colorScheme.outline),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const PersonAvatar(this.name, {super.key, this.radius = 22});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      child: Text(initial, style: TextStyle(fontWeight: FontWeight.w700, fontSize: radius * 0.8)),
    );
  }
}

/// Text field for rupee amounts (digits and up to 2 decimals).
class AmountField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.errorText,
    this.onChanged,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        TextInputFormatter.withFunction((oldValue, newValue) {
          return RegExp(r'^\d{0,13}(\.\d{0,2})?$').hasMatch(newValue.text) ? newValue : oldValue;
        }),
      ],
      decoration: InputDecoration(labelText: label, prefixText: '₹ ', errorText: errorText),
      onChanged: onChanged,
    );
  }
}

/// Read-only field that opens a date picker.
class DateField extends StatelessWidget {
  final String label;
  final LocalDate value;
  final LocalDate firstDate;
  final LocalDate lastDate;
  final ValueChanged<LocalDate> onChanged;
  final String? errorText;
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final initial = value.isBefore(firstDate) ? firstDate : (value.isAfter(lastDate) ? lastDate : value);
        final picked = await showDatePicker(
          context: context,
          initialDate: initial.toDateTime(),
          firstDate: firstDate.toDateTime(),
          lastDate: lastDate.toDateTime(),
        );
        if (picked != null) onChanged(LocalDate.fromDateTime(picked));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
          errorText: errorText,
        ),
        child: Text(formatDate(value)),
      ),
    );
  }
}

/// A list-tile style chooser that opens a simple dialog of options.
class ChoiceTile<T> extends StatelessWidget {
  final String title;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final IconData? icon;
  const ChoiceTile({
    super.key,
    required this.title,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: icon == null ? null : Icon(icon),
      title: Text(title),
      subtitle: Text(labelOf(value)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final picked = await showChoiceDialog<T>(context, title: title, value: value, options: options, labelOf: labelOf);
        if (picked != null && picked != value) onChanged(picked);
      },
    );
  }
}

Future<T?> showChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required T value,
  required List<T> options,
  required String Function(T) labelOf,
}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        for (final o in options)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, o),
            child: Row(
              children: [
                Icon(o == value ? Icons.check_circle : Icons.circle_outlined,
                    color: o == value ? Theme.of(ctx).colorScheme.primary : null),
                const SizedBox(width: 12),
                Expanded(child: Text(labelOf(o))),
              ],
            ),
          ),
      ],
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final s = S.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
  ));
}

void showError(BuildContext context, Object error) => showSnack(context, S.of(context).error(error), error: true);

/// Wraps a page body to a readable max width on large screens.
class PageBody extends StatelessWidget {
  final Widget child;
  const PageBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child));
}
