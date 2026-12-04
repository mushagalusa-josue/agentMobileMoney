import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;

import 'api_client.dart';
import 'server_money.dart';

Future<Uint8List> connectedReport(
  DateTime date,
  List<Json> transactions, {
  List<Json>? adjustments,
  String filterSummary = '',
}) {
  String amount(Object? value, Object? currency) =>
      money(value, currency).replaceAll(RegExp(r'[\u00a0\u202f]'), ' ');
  final document = pdf.Document(title: 'Rapport MobiFloat - ${dayLabel(date)}');
  document.addPage(
    pdf.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      maxPages: 10000,
      header: (_) => pdf.Text('MOBIFLOAT  /  ${dayLabel(date)}'),
      footer: (context) =>
          pdf.Text('Page ${context.pageNumber} / ${context.pagesCount}'),
      build: (_) => [
        pdf.SizedBox(height: 12),
        pdf.Text(
          'Rapport journalier',
          style: pdf.TextStyle(fontSize: 22, fontWeight: pdf.FontWeight.bold),
        ),
        if (filterSummary.isNotEmpty) pdf.Text('Filtres : $filterSummary'),
        pdf.SizedBox(height: 12),
        pdf.TableHelper.fromTextArray(
          headers: [
            'Devise',
            'Dépôts',
            'Retraits',
            'Transferts',
            'Frais',
            'Espèces reçues',
            'Espèces remises',
          ],
          data: [
            for (final code in moneyCurrencies)
              [
                code,
                for (final type in transactionTypes.keys)
                  amount(
                    _sum(
                      transactions,
                      'transactionAmount',
                      'transactionCurrency',
                      code,
                      type: type,
                    ),
                    code,
                  ),
                amount(_sum(transactions, 'fees', 'feeCurrency', code), code),
                amount(
                  _sum(
                    transactions,
                    'cashAmount',
                    'cashCurrency',
                    code,
                    type: 'clientDeposit',
                  ),
                  code,
                ),
                amount(
                  _sum(
                    transactions,
                    'cashAmount',
                    'cashCurrency',
                    code,
                    type: 'clientWithdraw',
                  ),
                  code,
                ),
              ],
          ],
        ),
        pdf.SizedBox(height: 16),
        if (transactions.isEmpty)
          pdf.Text('Aucune transaction à cette date.')
        else
          pdf.TableHelper.fromTextArray(
            headers: [
              'Date',
              'Type',
              'Référence',
              'Montant électronique',
              'Espèces',
              'Frais',
            ],
            data: [
              for (final entry in transactions)
                [
                  timestamp(entry['createdAt']),
                  transactionLabel(entry['transactionType']),
                  entry['id'] ?? '',
                  amount(
                    entry['transactionAmount'],
                    entry['transactionCurrency'],
                  ),
                  entry['cashAmount'] == null
                      ? ''
                      : amount(entry['cashAmount'], entry['cashCurrency']),
                  amount(entry['fees'], entry['feeCurrency']),
                ],
            ],
          ),
        if (adjustments != null) ...[
          pdf.SizedBox(height: 20),
          pdf.Text(
            'Réapprovisionnements et rappels',
            style: pdf.TextStyle(fontWeight: pdf.FontWeight.bold),
          ),
          pdf.SizedBox(height: 8),
          if (adjustments.isEmpty)
            pdf.Text('Aucun réapprovisionnement ni rappel à cette date.')
          else
            pdf.TableHelper.fromTextArray(
              headers: ['Date', 'Mouvement', 'Solde', 'Montant', 'Motif'],
              data: [
                for (final entry in adjustments)
                  [
                    timestamp(entry['createdAt']),
                    entry['adjustmentType'] == 'negative'
                        ? 'Rappel'
                        : 'Réapprovisionnement',
                    adjustmentTargets[entry['target']] ?? '',
                    amount(entry['adjustmentAmount'], entry['currency']),
                    entry['reason'] ?? '',
                  ],
              ],
            ),
        ],
      ],
    ),
  );
  return document.save();
}

num _sum(
  List<Json> entries,
  String value,
  String currency,
  String code, {
  String? type,
}) {
  var cents = BigInt.zero;
  for (final entry in entries) {
    final amount = entry[value];
    if (entry[currency] == code &&
        amount is num &&
        (type == null || entry['transactionType'] == type)) {
      cents += BigInt.parse(amount.toStringAsFixed(2).replaceAll('.', ''));
    }
  }
  return cents.toDouble() / 100;
}
