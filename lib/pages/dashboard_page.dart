import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';
import '../widgets/metrics.dart';
import '../widgets/operator_balances.dart';
import '../widgets/page_layout.dart';
import '../widgets/panel.dart';
import '../widgets/transaction_list.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.ledger,
    required this.ledgers,
    required this.entries,
    required this.thresholds,
    required this.role,
    required this.addButton,
    required this.onViewTransactions,
    required this.onSelect,
  });

  final Ledger ledger;
  final Map<Currency, Ledger> ledgers;
  final List<Transaction> entries;
  final BalanceAmounts thresholds;
  final Role role;
  final Widget addButton;
  final VoidCallback onViewTransactions;
  final ValueChanged<Transaction> onSelect;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = entries
        .where((entry) => DateUtils.isSameDay(now, entry.date))
        .toList();
    final cash = ledger.cashFor(entries);
    final operatorBalances = {
      for (final operator in Operator.values)
        operator: ledger.floatFor(operator, entries),
    };
    final shortfalls = {
      if (cash < thresholds.cash && thresholds.cash > 0)
        'Espèces en caisse': thresholds.cash - cash,
      for (final balance in operatorBalances.entries)
        if (balance.value < thresholds.forOperator(balance.key) &&
            thresholds.forOperator(balance.key) > 0)
          balance.key.label:
              thresholds.forOperator(balance.key) - balance.value,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Tableau de bord',
          '${dateLabel(now)} · ${role.label}',
          addButton,
        ),
        if (shortfalls.isNotEmpty) ...[
          const SizedBox(height: 16),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sectionTitle('Soldes à réapprovisionner'),
                const SizedBox(height: 8),
                for (final shortfall in shortfalls.entries)
                  Text(
                    '${shortfall.key} · Ajouter ${ledger.currency.format(shortfall.value)}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [navy, Color(0xff115b62)]),
          ),
          child: metricGrid([
            summary(
              'Montant électronique total',
              ledger.currency.format(
                operatorBalances.values.fold(
                  0,
                  (sum, balance) => sum + balance,
                ),
              ),
              Icons.account_balance_wallet_outlined,
            ),
            summary(
              'Espèces en caisse',
              ledger.currency.format(cash),
              Icons.payments_outlined,
            ),
            summary(
              'Opérations aujourd’hui',
              '${today.length}',
              Icons.swap_vert_rounded,
            ),
          ], minWidth: 205),
        ),
        const SizedBox(height: 24),
        sectionTitle('Soldes par opérateur'),
        const SizedBox(height: 12),
        OperatorBalances(ledgers: ledgers, showRates: true),
        const SizedBox(height: 24),
        sectionTitle('Activité du jour'),
        const SizedBox(height: 12),
        dayMetrics(Totals(today), ledger.currency),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: sectionTitle('Transactions récentes')),
            TextButton(
              onPressed: onViewTransactions,
              child: const Text('Tout voir'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TransactionList(
          currency: ledger.currency,
          items: entries.take(5).toList(),
          onSelect: onSelect,
        ),
      ],
    );
  }
}
