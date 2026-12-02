import 'package:flutter/material.dart';

import '../data/ledger.dart';

class JournalNoteDialog extends StatefulWidget {
  const JournalNoteDialog({
    super.key,
    required this.currency,
    required this.title,
    this.description,
    this.expectedCash,
    this.previousClosing,
  });

  final Currency currency;
  final String title;
  final String? description;
  final int? expectedCash;
  final CashClosing? previousClosing;

  @override
  State<JournalNoteDialog> createState() => _JournalNoteDialogState();
}

class _JournalNoteDialogState extends State<JournalNoteDialog> {
  final _form = GlobalKey<FormState>();
  String _note = '';
  late int? _counted = widget.previousClosing?.counted;

  @override
  Widget build(BuildContext context) {
    final expected = widget.expectedCash;
    final description = widget.description;
    final counted = _counted;
    final previousCount = widget.previousClosing?.counted;
    final currency = widget.currency;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 390,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (description != null) ...[
                Text(description),
                const SizedBox(height: 12),
              ],
              if (expected != null) ...[
                Text('Solde attendu : ${widget.currency.format(expected)}'),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: previousCount == null
                      ? null
                      : currency.input(previousCount),
                  decoration: InputDecoration(
                    labelText: 'Espèces comptées (${currency.code})',
                  ),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: currency == Currency.usd,
                  ),
                  onChanged: (value) =>
                      setState(() => _counted = currency.parse(value)),
                  validator: (value) => currency.parse(value ?? '') == null
                      ? 'Saisissez un montant compté valide.'
                      : null,
                ),
                if (counted != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    CashClosing(
                      expected: expected,
                      counted: counted,
                      note: '',
                    ).discrepancyLabel(widget.currency.format),
                  ),
                ],
                const SizedBox(height: 12),
              ],
              TextFormField(
                initialValue: widget.previousClosing?.note,
                decoration: InputDecoration(
                  labelText: expected == null
                      ? 'Motif'
                      : 'Note sur l’écart (facultatif)',
                ),
                maxLength: 240,
                maxLines: 3,
                validator: (value) =>
                    expected == null && (value?.trim().isEmpty ?? true)
                    ? 'Saisissez un motif.'
                    : null,
                onSaved: (value) => _note = value?.trim() ?? '',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Retour'),
        ),
        FilledButton(
          onPressed: () {
            final form = _form.currentState!;
            if (!form.validate()) return;
            form.save();
            if (expected == null) {
              Navigator.pop(context, _note);
            } else {
              Navigator.pop(
                context,
                CashClosing(
                  expected: expected,
                  counted: _counted!,
                  note: _note,
                ),
              );
            }
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
