import 'package:flutter/material.dart';

import '../data/ledger.dart';
import '../widgets/metrics.dart';
import '../widgets/operator_badge.dart';
import '../widgets/page_layout.dart';
import '../widgets/panel.dart';
import '../widgets/transaction_list.dart';

class ReportPage extends StatelessWidget {
  const ReportPage({
    super.key,
    required this.currency,
    required this.reportDate,
    required this.daily,
    required this.replenishments,
    required this.expectedCash,
    required this.closing,
    required this.onRecordClosing,
    required this.onPickDate,
    required this.onExport,
    required this.onSelect,
  });

  final Currency currency;
  final DateTime reportDate;
  final List<Transaction> daily;
  final List<Replenishment> replenishments;
  final int expectedCash;
  final CashClosing? closing;
  final VoidCallback? onRecordClosing;
  final VoidCallback onPickDate;
  final VoidCallback? onExport;
  final ValueChanged<Transaction> onSelect;

  @override
  Widget build(BuildContext context) {
    final totals = Totals(daily);
    final savedClosing = closing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Rapport journalier',
          '${daily.length} opération(s) le ${dateLabel(reportDate)}',
          FilledButton.icon(
            onPressed: onExport,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Exporter en PDF'),
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(dateLabel(reportDate)),
            onPressed: onPickDate,
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              sectionTitle('Clôture de caisse'),
              const SizedBox(height: 8),
              Text(
                'Solde attendu : ${currency.format(savedClosing?.expected ?? expectedCash)}',
              ),
              if (savedClosing != null) ...[
                Text(
                  'Espèces comptées : ${currency.format(savedClosing.counted)}',
                ),
                Text(savedClosing.discrepancyLabel(currency.format)),
                if (savedClosing.note.isNotEmpty)
                  Text('Note : ${savedClosing.note}'),
                if (savedClosing.expected != expectedCash)
                  Text(
                    'Solde attendu après mise à jour du journal : ${currency.format(expectedCash)}',
                  ),
              ] else
                const Text('Clôture non enregistrée.'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRecordClosing,
                child: Text(
                  savedClosing == null
                      ? 'Saisir la clôture'
                      : 'Mettre à jour la clôture',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        dayMetrics(totals, currency),
        const SizedBox(height: 24),
        sectionTitle('Récapitulatif par opérateur'),
        const SizedBox(height: 12),
        metricGrid([
          for (final op in Operator.values)
            Panel(
              child: _operatorReport(
                op,
                Totals(daily.where((entry) => entry.operator == op).toList()),
              ),
            ),
        ], minWidth: 205),
        const SizedBox(height: 24),
        sectionTitle('Opérations de la journée'),
        const SizedBox(height: 12),
        TransactionList(currency: currency, items: daily, onSelect: onSelect),
        const SizedBox(height: 24),
        sectionTitle('Réapprovisionnements'),
        const SizedBox(height: 12),
        Panel(
          child: replenishments.isEmpty
              ? const Text('Aucun réapprovisionnement à cette date.')
              : Column(
                  children: [
                    for (final movement in replenishments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(movement.type.label),
                        subtitle: Text(
                          [
                            timeLabel(movement.date),
                            if (movement.operator != null)
                              movement.operator!.label,
                            if (movement.reference.isNotEmpty)
                              'Réf. ${movement.reference}',
                            if (movement.provider.isNotEmpty) movement.provider,
                          ].join(' · '),
                        ),
                        trailing: Text(currency.format(movement.amount)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _operatorReport(Operator op, Totals totals) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      badge(op),
      const SizedBox(height: 10),
      Text('${totals.entries.length} opération(s)'),
      Text('Dépôts : ${currency.format(totals.volume(Operation.deposit))}'),
      Text(
        'Retraits : ${currency.format(totals.volume(Operation.withdrawal))}',
      ),
      Text('Commissions : ${currency.format(totals.commissions)}'),
    ],
  );
}
