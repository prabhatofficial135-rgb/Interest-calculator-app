import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';

/// Settings: loan defaults, language, security and data.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final settings = ref.watch(currentSettingsProvider);
    final repo = ref.read(settingsRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.tabSettings)),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            _Header(s.loanDefaults),
            ChoiceTile<RateMode>(
              icon: Icons.percent,
              title: s.defaultRateMode,
              value: settings.defaultRateMode,
              options: RateMode.values,
              labelOf: s.rateModeLabel,
              onChanged: repo.setRateMode,
            ),
            ChoiceTile<InterestType>(
              icon: Icons.functions,
              title: s.defaultInterestType,
              value: settings.defaultInterestType,
              options: InterestType.values,
              labelOf: s.interestTypeName,
              onChanged: repo.setInterestType,
            ),
            ChoiceTile<CompoundFrequency>(
              icon: Icons.event_repeat,
              title: s.compoundingFrequency,
              value: settings.defaultCompoundFrequency,
              options: CompoundFrequency.values,
              labelOf: s.frequencyLabel,
              onChanged: repo.setFrequency,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.rule),
              title: Text(s.compoundExemption),
              subtitle: Text(s.compoundExemptionHint),
              value: settings.defaultCompoundExemption,
              onChanged: repo.setExemption,
            ),
            ChoiceTile<Rounding>(
              icon: Icons.exposure,
              title: s.rounding,
              value: settings.defaultRounding,
              options: Rounding.values,
              labelOf: s.roundingLabel,
              onChanged: repo.setRounding,
            ),
            _Header(s.language),
            ChoiceTile<String>(
              key: const Key('language-tile'),
              icon: Icons.translate,
              title: s.language,
              value: settings.language,
              options: const ['en', 'hi'],
              labelOf: (v) => v == 'hi' ? 'हिन्दी' : 'English',
              onChanged: repo.setLanguage,
            ),
            // M6: security and data sections
            _Header(s.about),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(s.appTitle),
              subtitle: Text(s.aboutText),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}
