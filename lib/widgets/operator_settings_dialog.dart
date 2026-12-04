import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';

class OperatorSettingsDialog extends StatefulWidget {
  const OperatorSettingsDialog({
    super.key,
    required this.settings,
    this.inline = false,
    this.onSave,
  });

  final Json settings;
  final bool inline;
  final Future<void> Function(Json)? onSave;

  @override
  State<OperatorSettingsDialog> createState() => _OperatorSettingsDialogState();
}

class _OperatorSettingsDialogState extends State<OperatorSettingsDialog> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _save(Json changes) async {
    if (_busy || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    if (!widget.inline) {
      Navigator.pop(context, changes);
      return;
    }
    if (changes.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave!(changes);
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Enregistrement impossible. Réessayez.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialRate = widget.settings['exchangeRate'] as num?;
    final initialCurrencies = (widget.settings['allowedCurrencies'] as List)
        .cast<String>()
        .toSet();
    final changes = <String, dynamic>{};
    final fields = AbsorbPointer(
      absorbing: _busy,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FormField<Set<String>>(
              initialValue: initialCurrencies,
              validator: (value) => value == null || value.isEmpty
                  ? 'Sélectionnez au moins une devise.'
                  : null,
              onSaved: (value) {
                final selected = value!;
                if (selected.length != initialCurrencies.length ||
                    !selected.containsAll(initialCurrencies)) {
                  changes['allowedCurrencies'] = selected.toList();
                }
              },
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Devises autorisées'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final currency in moneyCurrencies)
                        FilterChip(
                          label: Text(currency),
                          selected: field.value!.contains(currency),
                          onSelected: (selected) {
                            final currencies = {...field.value!};
                            if (selected) {
                              currencies.add(currency);
                            } else {
                              currencies.remove(currency);
                            }
                            field.didChange(currencies);
                          },
                        ),
                    ],
                  ),
                  if (field.errorText case final message?)
                    Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: initialRate?.toStringAsFixed(8),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Taux d’échange',
                helperText: 'CDF pour 1 USD',
              ),
              validator: (text) {
                final normalized = _normalize(text);
                if (normalized.isEmpty && initialRate == null) return null;
                final amount = num.tryParse(normalized);
                return RegExp(
                          r'^\d{1,7}(?:\.\d{1,8})?$',
                        ).hasMatch(normalized) &&
                        amount != null &&
                        amount > 0 &&
                        amount <= 1000000
                    ? null
                    : 'Saisissez un taux positif jusqu’à 1 000 000, avec 8 décimales au maximum.';
              },
              onSaved: (text) {
                final amount = num.tryParse(_normalize(text));
                if (amount != null && amount != initialRate)
                  changes['exchangeRate'] = amount;
              },
            ),
            const SizedBox(height: 12),
            _feeField('Frais de retrait (%)', 'clientWithdrawFee', changes),
            const SizedBox(height: 12),
            _feeField(
              'Frais de transfert entre clients (%)',
              'clientToClientTransactionFee',
              changes,
            ),
            const SizedBox(height: 12),
            const Text('Frais de dépôt : 0 % (fixés par le serveur).'),
          ],
        ),
      ),
    );
    final actions = <Widget>[
      if (!widget.inline)
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
      FilledButton(
        onPressed: _busy || (widget.inline && widget.onSave == null)
            ? null
            : () => _save(changes),
        child: Text(_busy ? 'Enregistrement…' : 'Enregistrer'),
      ),
    ];
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fields,
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (widget.inline) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(spacing: 8, children: actions),
          ),
        ],
      ],
    );
    if (widget.inline) return content;
    return AlertDialog(
      title: const Text('Réglages de l’opérateur'),
      scrollable: true,
      content: content,
      actions: actions,
    );
  }

  Widget _feeField(String label, String key, Json changes) {
    final initial = widget.settings[key] as num? ?? 0;
    return TextFormField(
      initialValue: initial.toStringAsFixed(4),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      validator: (text) {
        final normalized = _normalize(text);
        final amount = num.tryParse(normalized);
        return RegExp(r'^\d{1,3}(?:\.\d{1,4})?$').hasMatch(normalized) &&
                amount != null &&
                amount <= 100
            ? null
            : 'Saisissez un pourcentage de 0 à 100, avec 4 décimales au maximum.';
      },
      onSaved: (text) {
        final amount = num.parse(_normalize(text));
        if (amount != initial) changes[key] = amount;
      },
    );
  }

  String _normalize(String? text) => (text ?? '').trim().replaceAll(',', '.');
}
