import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import 'panel.dart';
import 'equal_height_cards.dart';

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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in {
                'admin': 'Admins',
                'agent': 'Agents',
                'user': 'Clients',
              }.entries)
                Chip(
                  label: Text(
                    '${entry.value} : ${(operator['usersByRole'] as Json?)?[entry.key] ?? 0}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          BalanceCards(
            children: [
              BalanceCard('Balance physique', operator['realActualCash']),
              BalanceCard(
                'Balance électronique',
                operator['electronicActualBalance'],
                fees: operator['feesCollected'],
              ),
            ],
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

class BalanceCards extends StatelessWidget {
  const BalanceCards({super.key, required this.children});

  final List<BalanceCard> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final sideBySide =
          constraints.maxWidth >= MediaQuery.textScalerOf(context).scale(600);
      return EqualHeightCards(columns: sideBySide ? 2 : 1, children: children);
    },
  );
}

class BalanceCard extends StatelessWidget {
  const BalanceCard(this.title, this.value, {super.key, this.fees});

  final String title;
  final Object? value;
  final Object? fees;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final balances = value is Json ? value : const <String, dynamic>{};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            if (fees case final Json collected) ...[
              const SizedBox(height: 8),
              Text(
                'Frais encaissés (cumul)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  for (final code in moneyCurrencies)
                    Text(
                      money(collected[code], code),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ],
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
        trailing: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width < 600 ? 115 : 240,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(money(item['amount'], item['currency'])),
          ),
        ),
        onTap: isTransaction && onReceipt != null
            ? () => onReceipt!(item['id'] as String)
            : null,
      ),
    );
  }
}
