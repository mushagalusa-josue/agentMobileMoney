import 'package:flutter/material.dart';

import '../data/ledger.dart';
import 'panel.dart';

class TransactionBalancePreview extends StatelessWidget {
  const TransactionBalancePreview({
    super.key,
    required this.currency,
    required this.cash,
    required this.floats,
    required this.balanceError,
  });

  final Currency currency;
  final int cash;
  final Map<Operator, int> floats;
  final String? balanceError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorStyle = TextStyle(color: theme.colorScheme.error);
    return SizedBox(
      width: double.infinity,
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Soldes après l’opération', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              'Espèces en caisse : ${currency.format(cash)}',
              style: cash < 0 ? errorStyle : null,
            ),
            for (final entry in floats.entries)
              Text(
                'Montant ${entry.key.label} : ${currency.format(entry.value)}',
                style: entry.value < 0 ? errorStyle : null,
              ),
            if (balanceError != null) ...[
              const SizedBox(height: 8),
              Text(balanceError!, style: errorStyle),
            ],
          ],
        ),
      ),
    );
  }
}
