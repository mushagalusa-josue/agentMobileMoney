import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import 'panel.dart';

class OperatorBalanceCard extends StatelessWidget {
  const OperatorBalanceCard(this.operator, {super.key, this.onAdjust});

  final Json operator;
  final ValueChanged<String>? onAdjust;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            operator['name'] as String,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          BalanceCard('Réserve de caisse', operator['realActualCash']),
          BalanceCard(
            'Réserve électronique',
            operator['electronicActualBalance'],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: onAdjust == null
                    ? null
                    : () => onAdjust!(operator['id'] as String),
                child: const Text('Réapprovisionner'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class BalanceCard extends StatelessWidget {
  const BalanceCard(this.title, this.value, {super.key});

  final String title;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final balances = value is Json ? value : const <String, dynamic>{};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Wrap(
              spacing: 24,
              runSpacing: 4,
              children: [
                for (final code in moneyCurrencies)
                  Text('$code · ${money(balances[code], code)}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardActivityTile extends StatelessWidget {
  const DashboardActivityTile(this.item, {super.key, this.onReceipt});

  final Json item;
  final ValueChanged<String>? onReceipt;

  @override
  Widget build(BuildContext context) {
    final isTransaction = item['kind'] == 'transaction';
    final adjustment = (item['type'] as String? ?? '').split(':');
    final target = adjustmentTargets[adjustment.first] ?? 'Ajustement';
    final direction = adjustment.last == 'negative'
        ? 'Rappel'
        : 'Réapprovisionnement';
    return Card(
      child: ListTile(
        title: Text(
          isTransaction
              ? transactionLabel(item['type'])
              : '$direction · $target',
        ),
        subtitle: Text(
          [
            timestamp(item['createdAt']),
            if (item['reason'] case final String reason) reason,
          ].join(' · '),
        ),
        trailing: Text(money(item['amount'], item['currency'])),
        onTap: isTransaction && onReceipt != null
            ? () => onReceipt!(item['id'] as String)
            : null,
      ),
    );
  }
}
