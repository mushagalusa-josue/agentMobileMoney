import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../widgets/panel.dart';

class ReplenishmentPage extends StatefulWidget {
  const ReplenishmentPage({
    super.key,
    required this.ledgers,
    required this.initialCurrency,
  });

  final Map<Currency, Ledger> ledgers;
  final Currency initialCurrency;

  @override
  State<ReplenishmentPage> createState() => _ReplenishmentPageState();
}

class _ReplenishmentPageState extends State<ReplenishmentPage> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _provider = TextEditingController();
  late Currency _currency = widget.initialCurrency;
  ReplenishmentType _type = ReplenishmentType.cashContribution;
  Operator _operator = Operator.mpesa;
  bool _saving = false;
  String? _error;

  Ledger get _ledger => widget.ledgers[_currency]!;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _provider.dispose();
    super.dispose();
  }

  Replenishment _draft(int amount) {
    final now = DateTime.now();
    return Replenishment(
      id: 'replenishment-${now.microsecondsSinceEpoch}',
      date: now,
      type: _type,
      amount: amount,
      operator: _type.needsOperator ? _operator : null,
      reference: _reference.text.trim(),
      provider: _provider.text.trim(),
    );
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    final movement = _draft(_currency.parse(_amount.text)!);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final error = await _ledger.saveReplenishment(movement);
      if (!mounted) return;
      if (error == null) {
        Navigator.pop(context, true);
        return;
      }
      setState(() => _error = error);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Enregistrement impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final movement = _draft(_currency.parse(_amount.text) ?? 0);
    final cash = _ledger.cashFor(_ledger.transactions);
    final float = _ledger.floatFor(_operator, _ledger.transactions);
    final cashAfter = cash + movement.cashChange;
    final floatAfter = float + movement.floatChange;
    final shortfall = cashAfter < 0
        ? -cashAfter
        : (floatAfter < 0 ? -floatAfter : 0);
    final source = switch (_type) {
      ReplenishmentType.floatPurchase => 'Espèces en caisse',
      ReplenishmentType.cashConversion => _operator.label,
      _ => 'Fonds externes',
    };
    final destination = switch (_type) {
      ReplenishmentType.floatPurchase ||
      ReplenishmentType.externalFloat => _operator.label,
      _ => 'Espèces en caisse',
    };
    final errorStyle = TextStyle(color: Theme.of(context).colorScheme.error);

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Réapprovisionnement')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Panel(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<Currency>(
                          initialValue: _currency,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Devise',
                          ),
                          items: [
                            for (final currency in Currency.values)
                              DropdownMenuItem(
                                value: currency,
                                child: Text(currency.selectionLabel),
                              ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) => setState(() {
                                  _currency = value!;
                                  _error = null;
                                }),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<ReplenishmentType>(
                          initialValue: _type,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Mouvement',
                          ),
                          items: [
                            for (final type in ReplenishmentType.values)
                              DropdownMenuItem(
                                value: type,
                                child: Text(
                                  type.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) => setState(() {
                                  _type = value!;
                                  _error = null;
                                }),
                        ),
                        if (_type.needsOperator) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<Operator>(
                            initialValue: _operator,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText:
                                  _type == ReplenishmentType.cashConversion
                                  ? 'Opérateur source'
                                  : 'Opérateur à réapprovisionner',
                            ),
                            items: [
                              for (final operator in Operator.values)
                                DropdownMenuItem(
                                  value: operator,
                                  child: Text(operator.label),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (value) => setState(() {
                                    _operator = value!;
                                    _error = null;
                                  }),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          enabled: !_saving,
                          controller: _amount,
                          decoration: InputDecoration(
                            labelText: 'Montant en ${_currency.code}',
                          ),
                          keyboardType: TextInputType.numberWithOptions(
                            decimal: _currency == Currency.usd,
                          ),
                          onChanged: (_) => setState(() => _error = null),
                          validator: (value) =>
                              (_currency.parse(value ?? '') ?? 0) > 0
                              ? null
                              : 'Saisissez un montant valide supérieur à zéro.',
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          enabled: !_saving,
                          controller: _reference,
                          maxLength: 40,
                          decoration: const InputDecoration(
                            labelText: 'Référence (facultatif)',
                          ),
                        ),
                        TextFormField(
                          enabled: !_saving,
                          controller: _provider,
                          maxLength: 80,
                          decoration: const InputDecoration(
                            labelText: 'Fournisseur (facultatif)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Source : $source'),
                        Text('Destination : $destination'),
                        const SizedBox(height: 12),
                        Text(
                          'Soldes avant et après',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (_type != ReplenishmentType.externalFloat)
                          _balance('Espèces en caisse', cash, cashAfter),
                        if (_type.needsOperator)
                          _balance(_operator.label, float, floatAfter),
                        if (shortfall > 0)
                          Text(
                            'Solde source insuffisant. Il manque ${_currency.format(shortfall)}.',
                            style: errorStyle,
                          ),
                        if (_error != null) Text(_error!, style: errorStyle),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _saving || shortfall > 0 ? null : _submit,
                          icon: const Icon(Icons.add),
                          label: Text(
                            _saving ? 'Enregistrement…' : 'Réapprovisionner',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _balance(String label, int before, int after) =>
      Text('$label : ${_currency.format(before)} → ${_currency.format(after)}');
}
