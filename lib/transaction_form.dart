import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ledger.dart';

class TransactionForm extends StatefulWidget {
  const TransactionForm({super.key, this.existing, required this.entries});
  final Transaction? existing;
  final List<Transaction> entries;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final formKey = GlobalKey<FormState>();
  late final reference = TextEditingController(
    text: widget.existing?.reference,
  );
  late final amount = TextEditingController(
    text: widget.existing?.amount.toString(),
  );
  String? balanceError;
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
    final now = DateTime.now();
    final entry = Transaction(
      id: widget.existing?.id ?? now.microsecondsSinceEpoch.toString(),
      reference: reference.text.trim(),
      operator: operator,
      operation: operation,
      amount: int.parse(amount.text),
      date: widget.existing?.date ?? now,
    );
    final error = Ledger.balanceError([
      ...widget.entries.where((current) => current.id != entry.id),
      entry,
    ]);
    if (error != null) {
      setState(() => balanceError = error);
      return;
    }
    Navigator.pop(context, entry);
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(amount.text) ?? 0;
    final commission = operator.commissionFor(value);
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
                  if (widget.entries.any(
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
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  TextInputFormatter.withFunction((previous, current) {
                    return RegExp(r'^[0-9]{0,9}$').hasMatch(current.text)
                        ? current
                        : previous;
                  }),
                ],
                decoration: const InputDecoration(labelText: 'Montant en CDF'),
                onChanged: (_) => setState(() {}),
                validator: (value) => (int.tryParse(value ?? '') ?? 0) > 0
                    ? null
                    : 'Saisissez un montant supérieur à zéro.',
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Commission estimée : ${cdf(commission)}'),
              ),
              if (balanceError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    balanceError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: submit, child: const Text('Enregistrer')),
      ],
    );
  }
}
