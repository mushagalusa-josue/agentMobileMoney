import 'package:flutter/material.dart';

import '../data/ledger.dart';

class BalanceThresholdForm extends StatelessWidget {
  BalanceThresholdForm({
    super.key,
    required this.currency,
    required this.amounts,
    this.opening = false,
  });

  final Currency currency;
  final BalanceAmounts amounts;
  final bool opening;
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    var cash = amounts.cash;
    final operators = <Operator, int>{};
    return AlertDialog(
      title: Text(opening ? 'Soldes de départ' : 'Seuils d’alerte'),
      scrollable: true,
      content: SizedBox(
        width: 390,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                opening
                    ? 'Saisissez les soldes disponibles en ${currency.code} avant la première opération.'
                    : 'Saisissez les soldes minimums en ${currency.code}. 0 désactive l’alerte.',
              ),
              const SizedBox(height: 16),
              _field('Espèces en caisse', cash, (value) => cash = value),
              for (final operator in Operator.values) ...[
                const SizedBox(height: 12),
                _field(
                  operator.label,
                  amounts.forOperator(operator),
                  (value) => operators[operator] = value,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            final form = _formKey.currentState!;
            if (!form.validate()) return;
            form.save();
            Navigator.pop(
              context,
              BalanceAmounts(cash: cash, operators: operators),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }

  Widget _field(String label, int initialValue, ValueChanged<int> onSaved) {
    return TextFormField(
      initialValue: currency.input(initialValue),
      keyboardType: TextInputType.numberWithOptions(
        decimal: currency == Currency.usd,
      ),
      decoration: InputDecoration(labelText: label),
      validator: (value) => currency.parse(value ?? '') == null
          ? 'Saisissez un montant valide.'
          : null,
      onSaved: (value) => onSaved(currency.parse(value!)!),
    );
  }
}
