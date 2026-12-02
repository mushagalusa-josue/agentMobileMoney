import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';
import '../widgets/page_layout.dart';
import '../widgets/panel.dart';
import '../widgets/transaction_list.dart';

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({
    super.key,
    required this.currencyFilter,
    required this.entries,
    required this.query,
    required this.operatorFilter,
    required this.operationFilter,
    required this.addButton,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onOperatorChanged,
    required this.onOperationChanged,
    required this.onCurrencyChanged,
    required this.onSelect,
  });

  final Currency? currencyFilter;
  final List<CurrencyTransaction> entries;
  final TextEditingController query;
  final Operator? operatorFilter;
  final Operation? operationFilter;
  final Widget addButton;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<Operator?> onOperatorChanged;
  final ValueChanged<Operation?> onOperationChanged;
  final ValueChanged<Currency?> onCurrencyChanged;
  final ValueChanged<CurrencyTransaction> onSelect;

  @override
  Widget build(BuildContext context) {
    final search = query.text.trim().toLowerCase();
    final filtered = entries.where((item) {
      final (:currency, :entry) = item;
      return (currencyFilter == null || currencyFilter == currency) &&
          (operatorFilter == null || operatorFilter == entry.operator) &&
          (operationFilter == null || operationFilter == entry.operation) &&
          (entry.reference.toLowerCase().contains(search) ||
              entry.operator.label.toLowerCase().contains(search) ||
              entry.operation.label.toLowerCase().contains(search) ||
              currency
                  .input(entry.amount)
                  .contains(search.replaceAll(',', '.')));
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Transactions', 'Dépôts et retraits par opérateur', addButton),
        const SizedBox(height: 20),
        Panel(
          child: metricGrid([
            TextField(
              controller: query,
              onChanged: onSearchChanged,
              decoration: InputDecoration(
                labelText: 'Rechercher',
                hintText: 'Référence ou montant',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer la recherche',
                        onPressed: onClearSearch,
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
            DropdownButtonFormField<Operator>(
              value: operatorFilter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Opérateur'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tous les opérateurs'),
                ),
                for (final op in Operator.values)
                  DropdownMenuItem(value: op, child: Text(op.label)),
              ],
              onChanged: onOperatorChanged,
            ),
            DropdownButtonFormField<Operation>(
              value: operationFilter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Type d’opération'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tous les types'),
                ),
                for (final type in Operation.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: onOperationChanged,
            ),
            DropdownButtonFormField<Currency>(
              initialValue: currencyFilter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Devise'),
              hint: const Text('Toutes les devises'),
              items: [
                const DropdownMenuItem(child: Text('Toutes les devises')),
                for (final currency in Currency.values)
                  DropdownMenuItem(
                    value: currency,
                    child: Text(currency.selectionLabel),
                  ),
              ],
              onChanged: onCurrencyChanged,
            ),
          ], minWidth: 190),
        ),
        const SizedBox(height: 16),
        Text(
          '${filtered.length} opération(s)',
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 8),
        TransactionList.mixed(items: filtered, onSelect: onSelect),
      ],
    );
  }
}
