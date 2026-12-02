import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;

import '../data/ledger.dart';

Future<Uint8List> dailyReport(
  DateTime date,
  List<Transaction> entries, {
  required Currency currency,
  required List<Replenishment> replenishments,
  required int expectedCash,
  required CashClosing? closing,
}) {
  final totals = Totals(entries);
  // The built-in PDF fonts cannot render the narrow spaces produced by intl.
  String money(int amount) =>
      currency.format(amount).replaceAll(RegExp(r'[\u202f\u00a0]'), ' ');
  final document = pdf.Document(
    title: 'Rapport journalier - ${dateLabel(date)}',
  );
  document.addPage(
    pdf.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 1000,
      header: (context) =>
          pdf.Text('MOBIFLOAT  /  ${dateLabel(date)}  /  ${currency.code}'),
      footer: (context) => pdf.Align(
        alignment: pdf.Alignment.centerRight,
        child: pdf.Text('Page ${context.pageNumber} / ${context.pagesCount}'),
      ),
      build: (context) => [
        pdf.SizedBox(height: 16),
        pdf.Text(
          'Rapport journalier',
          style: pdf.TextStyle(fontSize: 25, fontWeight: pdf.FontWeight.bold),
        ),
        pdf.SizedBox(height: 12),
        pdf.Text(
          '${entries.length} opérations · Dépôts ${money(totals.volume(Operation.deposit))}',
        ),
        pdf.Text(
          'Retraits ${money(totals.volume(Operation.withdrawal))} · Commissions ${money(totals.commissions)}',
        ),
        pdf.SizedBox(height: 20),
        pdf.Text(
          'Clôture de caisse',
          style: pdf.TextStyle(fontWeight: pdf.FontWeight.bold),
        ),
        pdf.SizedBox(height: 8),
        pdf.Text('Solde attendu : ${money(closing?.expected ?? expectedCash)}'),
        if (closing != null) ...[
          pdf.Text('Espèces comptées : ${money(closing.counted)}'),
          pdf.Text(closing.discrepancyLabel(money)),
          if (closing.note.isNotEmpty) pdf.Text('Note : ${closing.note}'),
          if (closing.expected != expectedCash)
            pdf.Text(
              'Solde attendu après mise à jour du journal : ${money(expectedCash)}',
            ),
        ] else
          pdf.Text('Clôture non enregistrée.'),
        pdf.SizedBox(height: 20),
        pdf.Text(
          'Récapitulatif par opérateur',
          style: pdf.TextStyle(fontWeight: pdf.FontWeight.bold),
        ),
        pdf.SizedBox(height: 8),
        pdf.TableHelper.fromTextArray(
          headers: [
            'Opérateur',
            'Opérations',
            'Dépôts',
            'Retraits',
            'Commissions',
          ],
          data: [
            for (final operator in Operator.values)
              [
                operator.label,
                '${entries.where((entry) => entry.operator == operator).length}',
                money(
                  Totals(
                    entries
                        .where((entry) => entry.operator == operator)
                        .toList(),
                  ).volume(Operation.deposit),
                ),
                money(
                  Totals(
                    entries
                        .where((entry) => entry.operator == operator)
                        .toList(),
                  ).volume(Operation.withdrawal),
                ),
                money(
                  Totals(
                    entries
                        .where((entry) => entry.operator == operator)
                        .toList(),
                  ).commissions,
                ),
              ],
          ],
        ),
        pdf.SizedBox(height: 20),
        if (entries.isEmpty)
          pdf.Text('Aucune opération à cette date.')
        else
          pdf.TableHelper.fromTextArray(
            headers: [
              'Heure',
              'Référence',
              'Opérateur',
              'Type',
              'Montant',
              'Commission',
            ],
            data: [
              for (final entry in entries)
                [
                  timeLabel(entry.date),
                  entry.reference,
                  entry.operator.label,
                  entry.operation.label,
                  money(entry.amount),
                  money(entry.commission),
                ],
            ],
          ),
        pdf.SizedBox(height: 20),
        pdf.Text(
          'Réapprovisionnements',
          style: pdf.TextStyle(fontWeight: pdf.FontWeight.bold),
        ),
        pdf.SizedBox(height: 8),
        if (replenishments.isEmpty)
          pdf.Text('Aucun réapprovisionnement à cette date.')
        else
          pdf.TableHelper.fromTextArray(
            headers: [
              'Heure',
              'Mouvement',
              'Opérateur',
              'Montant',
              'Référence',
              'Fournisseur',
            ],
            data: [
              for (final movement in replenishments)
                [
                  timeLabel(movement.date),
                  movement.type.label,
                  movement.operator?.label ?? '',
                  money(movement.amount),
                  movement.reference,
                  movement.provider,
                ],
            ],
          ),
      ],
    ),
  );
  return document.save();
}
