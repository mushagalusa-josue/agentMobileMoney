import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/ledger.dart';
import '../widgets/page_layout.dart';
import '../widgets/panel.dart';

class CorrectionHistoryPage extends StatelessWidget {
  const CorrectionHistoryPage({
    super.key,
    required this.currency,
    required this.corrections,
  });

  final Currency currency;
  final List<Correction> corrections;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      sectionTitle('Historique des corrections'),
      const SizedBox(height: 12),
      if (corrections.isEmpty)
        const Panel(child: Text('Aucune correction enregistrée.')),
      for (final correction in corrections)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            padding: EdgeInsets.zero,
            child: _correctionTile(correction),
          ),
        ),
    ],
  );

  Widget _correctionTile(Correction correction) {
    final before = _values(correction.before);
    final after = correction.after;
    final updated = after == null ? null : _values(after);
    return ExpansionTile(
      title: Text(
        '${correction.before.reference} · ${after == null ? 'Annulée' : 'Modifiée'}',
      ),
      subtitle: Text(
        '${correction.author.label} (${correction.author.login}) · '
        '${DateFormat('dd/MM/yyyy HH:mm:ss').format(correction.time)}',
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Text('Motif : ${correction.reason}'),
        const SizedBox(height: 8),
        for (final field in before.entries)
          if (updated == null)
            Text('${field.key} : ${field.value}')
          else if (field.value != updated[field.key])
            Text('${field.key} : ${field.value} → ${updated[field.key]}'),
      ],
    );
  }

  Map<String, String> _values(Transaction entry) => {
    'Référence': entry.reference,
    'Opérateur': entry.operator.label,
    'Type': entry.operation.label,
    'Montant': currency.format(entry.amount),
    'Commission': currency.format(entry.commission),
    'Conversion': entry.conversion == null
        ? '—'
        : conversionLabel(entry.conversion!),
    'Date': '${dateLabel(entry.date)} ${timeLabel(entry.date)}',
  };
}
