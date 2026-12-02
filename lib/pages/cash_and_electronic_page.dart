import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../widgets/metrics.dart';
import '../widgets/operator_balances.dart';
import '../widgets/page_layout.dart';
import '../widgets/panel.dart';
import '../widgets/transaction_list.dart';

class CashAndElectronicPage extends StatelessWidget {
  const CashAndElectronicPage({
    super.key,
    required this.ledger,
    required this.ledgers,
    required this.entries,
    required this.addButton,
    required this.onSelect,
    required this.onEditThresholds,
    required this.onReplenish,
    this.onEditExchangeRate,
    this.canEditExchangeRate = false,
    this.onEditOpeningBalances,
  });

  final Ledger ledger;
  final Map<Currency, Ledger> ledgers;
  final List<Transaction> entries;
  final Widget addButton;
  final ValueChanged<Transaction> onSelect;
  final VoidCallback? onEditThresholds;
  final VoidCallback? onReplenish;
  final VoidCallback? onEditExchangeRate;
  final bool canEditExchangeRate;
  final VoidCallback? onEditOpeningBalances;

  @override
  Widget build(BuildContext context) {
    final balances = {
      for (final operator in Operator.values)
        operator: ledger.floatFor(operator, entries),
    };
    final electronicTotal = balances.values.fold(
      0,
      (sum, value) => sum + value,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Caisse et montants électroniques',
          'Soldes disponibles et mouvements de fonds',
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canEditExchangeRate)
                OutlinedButton.icon(
                  onPressed: onEditExchangeRate,
                  icon: const Icon(Icons.currency_exchange),
                  label: const Text('Taux de change'),
                ),
              FilledButton.icon(
                onPressed: onReplenish,
                icon: const Icon(Icons.add_card),
                label: const Text('Réapprovisionner'),
              ),
              if (ledger.canSetOpeningBalances)
                OutlinedButton.icon(
                  onPressed: onEditOpeningBalances,
                  icon: const Icon(Icons.account_balance_outlined),
                  label: const Text('Soldes de départ'),
                ),
              OutlinedButton.icon(
                onPressed: onEditThresholds,
                icon: const Icon(Icons.notifications_outlined),
                label: const Text('Seuils d’alerte'),
              ),
              addButton,
            ],
          ),
        ),
        const SizedBox(height: 20),
        metricGrid([
          Panel(
            child: summary(
              'Espèces en caisse',
              ledger.currency.format(ledger.cashFor(entries)),
              Icons.payments_outlined,
              dark: false,
            ),
          ),
          Panel(
            child: summary(
              'Montant électronique total',
              ledger.currency.format(electronicTotal),
              Icons.account_balance_wallet_outlined,
              dark: false,
            ),
          ),
        ], minWidth: 205),
        const SizedBox(height: 24),
        sectionTitle('Soldes par opérateur'),
        const SizedBox(height: 12),
        OperatorBalances(ledgers: ledgers),
        const SizedBox(height: 24),
        sectionTitle('Mouvements de caisse et électroniques'),
        const SizedBox(height: 12),
        TransactionList(
          currency: ledger.currency,
          items: entries,
          onSelect: onSelect,
          showBalanceChanges: true,
        ),
      ],
    );
  }
}
