import 'package:flutter/material.dart';

import '../data/ledger.dart';

class ExchangeRateDialog extends StatelessWidget {
  ExchangeRateDialog({super.key, this.rate});

  final ExchangeRate? rate;
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    ExchangeRate? updated;
    return AlertDialog(
      title: const Text('Taux de change'),
      scrollable: true,
      content: Form(
        key: _form,
        child: TextFormField(
          initialValue: rate?.input,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'FC pour 1 USD'),
          validator: (value) => ExchangeRate.parse(value ?? '') == null
              ? 'Saisissez un taux positif (deux décimales maximum).'
              : null,
          onSaved: (value) => updated = ExchangeRate.parse(value!),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            final form = _form.currentState!;
            if (!form.validate()) return;
            form.save();
            Navigator.pop(context, updated);
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
