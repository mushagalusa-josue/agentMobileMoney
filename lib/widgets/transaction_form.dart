import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/ledger.dart';
import 'transaction_balance_preview.dart';

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    this.existing,
    required this.ledgers,
    required this.initialCurrency,
    this.exchangeRate,
  });
  final Transaction? existing;
  final Map<Currency, Ledger> ledgers;
  final Currency initialCurrency;
  final ExchangeRate? exchangeRate;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final formKey = GlobalKey<FormState>();
  late Currency currency = widget.initialCurrency;
  bool convertAmount = false;
  Currency get inputCurrency => convertAmount ? currency.other : currency;
  Ledger get ledger => widget.ledgers[currency]!;
  late final reference = TextEditingController(
    text: widget.existing?.reference,
  );
  late final amount = TextEditingController(
    text: widget.existing == null
        ? null
        : currency.input(widget.existing!.amount),
  );
  late Operator operator = widget.existing?.operator ?? Operator.mpesa;
  late Operation operation = widget.existing?.operation ?? Operation.deposit;

  @override
  void dispose() {
    reference.dispose();
    amount.dispose();
    super.dispose();
  }

  void submit() {
    if (!formKey.currentState!.validate()) return;
    final entry = draft(transactionAmount(amount.text)!);
    if (ledger.balanceError(withDraft(entry)) != null) {
      setState(() {});
      return;
    }
    Navigator.pop(context, (currency: currency, entry: entry));
  }

  int? transactionAmount(String text) {
    final value = inputCurrency.parse(text);
    if (value == null || !convertAmount) return value;
    return widget.exchangeRate?.convert(value, inputCurrency);
  }

  Transaction draft(int value) {
    final now = DateTime.now();
    final key = reference.text.trim();
    final existing = widget.existing;
    return Transaction(
      id: widget.existing?.id ?? now.microsecondsSinceEpoch.toString(),
      reference: key.isEmpty ? 'en cours' : key,
      operator: operator,
      operation: operation,
      amount: value,
      date: widget.existing?.date ?? now,
      conversion: convertAmount && value > 0
          ? (
              source: inputCurrency,
              amount: inputCurrency.parse(amount.text)!,
              rateHundredths: widget.exchangeRate!.hundredths,
            )
          : existing?.amount == value
          ? existing?.conversion
          : null,
    );
  }

  List<Transaction> withDraft(Transaction entry) => [
    ...ledger.transactions.where((current) => current.id != entry.id),
    entry,
  ];

  @override
  Widget build(BuildContext context) {
    final value = transactionAmount(amount.text) ?? 0;
    final rate = widget.exchangeRate;
    final entry = draft(value);
    final projectedEntries = withDraft(entry);
    final balanceError = value > 0
        ? ledger.balanceError(projectedEntries)
        : null;
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Nouvelle transaction'
            : 'Modifier la transaction',
      ),
      scrollable: true,
      content: SizedBox(
        width: 390,
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Operator>(
                value: operator,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Opérateur'),
                items: [
                  for (final op in Operator.values)
                    DropdownMenuItem(value: op, child: Text(op.label)),
                ],
                onChanged: (value) => setState(() => operator = value!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Operation>(
                value: operation,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Type d’opération',
                ),
                items: [
                  for (final type in Operation.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) => setState(() => operation = value!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reference,
                onChanged: (_) => setState(() {}),
                inputFormatters: [LengthLimitingTextInputFormatter(24)],
                decoration: const InputDecoration(
                  labelText: 'Référence',
                  hintText: 'Ex. MM-1047',
                ),
                validator: (value) {
                  final key = value?.trim() ?? '';
                  if (!RegExp(r'^[A-Za-z0-9_-]{1,24}$').hasMatch(key)) {
                    return 'Saisissez une référence (lettres, chiffres ou tirets).';
                  }
                  if (ledger.transactions.any(
                    (entry) =>
                        entry.id != widget.existing?.id &&
                        entry.reference.toLowerCase() == key.toLowerCase(),
                  )) {
                    return 'Cette référence existe déjà.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: amount,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: inputCurrency == Currency.usd,
                      ),
                      decoration: InputDecoration(
                        labelText: convertAmount
                            ? 'Montant en ${inputCurrency.code}'
                            : 'Montant',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        final text = value ?? '';
                        if ((inputCurrency.parse(text) ?? 0) <= 0) {
                          return 'Saisissez un montant valide supérieur à zéro.';
                        }
                        if ((transactionAmount(text) ?? 0) <= 0) {
                          return 'Montant converti hors limites.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 125,
                    child: DropdownButtonFormField<Currency>(
                      initialValue: currency,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: convertAmount ? 'Devise finale' : 'Devise',
                      ),
                      items: [
                        for (final option in Currency.values)
                          DropdownMenuItem(
                            value: option,
                            child: Text(option.selectionLabel),
                          ),
                      ],
                      onChanged: widget.existing == null
                          ? (value) => setState(() => currency = value!)
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Convertir le montant'),
                subtitle: Text(
                  rate?.label ?? 'Taux à configurer par l’administrateur.',
                ),
                value: convertAmount,
                onChanged: rate == null
                    ? null
                    : (enabled) => setState(() => convertAmount = enabled),
              ),
              if (convertAmount && value > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Montant converti : ${currency.format(value)}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Commission estimée : ${currency.format(entry.commission)}',
                ),
              ),
              if (value > 0) ...[
                const SizedBox(height: 12),
                TransactionBalancePreview(
                  currency: currency,
                  cash: ledger.cashFor(projectedEntries),
                  floats: {
                    for (final op in {operator, ?widget.existing?.operator})
                      op: ledger.floatFor(op, projectedEntries),
                  },
                  balanceError: balanceError,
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
          onPressed: balanceError == null ? submit : null,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
