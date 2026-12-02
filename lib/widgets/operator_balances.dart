import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../theme/app_colors.dart';
import 'operator_badge.dart';
import 'page_layout.dart';
import 'panel.dart';

class OperatorBalances extends StatelessWidget {
  const OperatorBalances({
    super.key,
    required this.ledgers,
    this.showRates = false,
  });

  final Map<Currency, Ledger> ledgers;
  final bool showRates;

  @override
  Widget build(BuildContext context) => metricGrid([
    for (final operator in Operator.values)
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            badge(operator),
            const SizedBox(height: 12),
            for (final currency in Currency.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  currency.format(
                    ledgers[currency]!.floatFor(
                      operator,
                      ledgers[currency]!.transactions,
                    ),
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            if (showRates)
              Text(
                'Taux démo · ${operator.ratePerThousand / 10} %'.replaceAll(
                  '.',
                  ',',
                ),
                style: const TextStyle(color: muted),
              ),
          ],
        ),
      ),
  ], minWidth: 205);
}
