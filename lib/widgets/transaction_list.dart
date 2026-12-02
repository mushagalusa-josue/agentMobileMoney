import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';
import 'panel.dart';

class TransactionList extends StatelessWidget {
  TransactionList({
    super.key,
    required Currency currency,
    required List<Transaction> items,
    required ValueChanged<Transaction> onSelect,
    this.showBalanceChanges = false,
  }) : items = [for (final entry in items) (currency: currency, entry: entry)],
       onSelect = ((item) => onSelect(item.entry));

  const TransactionList.mixed({
    super.key,
    required this.items,
    required this.onSelect,
  }) : showBalanceChanges = false;

  final List<CurrencyTransaction> items;
  final ValueChanged<CurrencyTransaction> onSelect;
  final bool showBalanceChanges;

  String _signedAmount(Currency currency, int amount) =>
      '${amount > 0 ? '+' : ''}${currency.format(amount)}';

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Panel(
        child: Center(
          child: Text(
            'Aucune transaction à afficher.',
            style: TextStyle(color: muted),
          ),
        ),
      );
    }
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const Divider(height: 1, color: line),
            _tile(item),
          ],
        ],
      ),
    );
  }

  Widget _tile(CurrencyTransaction item) {
    final (:currency, :entry) = item;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: entry.operation == Operation.deposit
            ? const Color(0xffe3f4eb)
            : const Color(0xffffefdf),
        child: Icon(
          entry.operation == Operation.deposit
              ? Icons.south_west
              : Icons.north_east,
          size: 19,
          color: navy,
        ),
      ),
      title: Text(
        '${entry.operation.label} · ${entry.operator.label}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [
          '${entry.reference} · ${dateLabel(entry.date)} ${timeLabel(entry.date)}',
          if (showBalanceChanges) ...[
            'Caisse : ${_signedAmount(currency, entry.cashChange)}',
            'Électronique : ${_signedAmount(currency, entry.floatChange)}',
          ],
        ].join('\n'),
        style: const TextStyle(color: muted),
      ),
      onTap: () => onSelect(item),
      trailing: showBalanceChanges
          ? null
          : Text(
              currency.format(entry.amount),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
    );
  }
}
