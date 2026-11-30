import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../../domain/entities.dart';
import '../../state/providers.dart';
import '../common/widgets.dart';

/// Bottom sheet to add or edit a person. Returns the person id on save.
Future<int?> showPersonForm(BuildContext context, {Person? person}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PersonFormSheet(person: person),
  );
}

class PersonFormSheet extends ConsumerStatefulWidget {
  final Person? person;
  const PersonFormSheet({super.key, this.person});

  @override
  ConsumerState<PersonFormSheet> createState() => _PersonFormSheetState();
}

class _PersonFormSheetState extends ConsumerState<PersonFormSheet> {
  late final _name = TextEditingController(text: widget.person?.name ?? '');
  late final _phone = TextEditingController(text: widget.person?.phone ?? '');
  late final _notes = TextEditingController(text: widget.person?.notes ?? '');
  String? _nameError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = s.errNameRequired);
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      final existing = widget.person;
      int id;
      if (existing == null) {
        id = await repo.addPerson(name: _name.text, phone: _phone.text, notes: _notes.text);
      } else {
        id = existing.id;
        await repo.updatePerson(Person(id: id, name: _name.text, phone: _phone.text, notes: _notes.text));
      }
      if (mounted) Navigator.pop(context, id);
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.person == null ? s.addPerson : s.editPerson,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              key: const Key('person-name'),
              controller: _name,
              autofocus: widget.person == null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.name, errorText: _nameError),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('person-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: s.phone, prefixIcon: const Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: s.notes),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('person-save'),
              onPressed: _saving ? null : _save,
              child: Text(s.save),
            ),
          ],
        ),
      ),
    );
  }
}
