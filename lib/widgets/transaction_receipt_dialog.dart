import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';

class TransactionReceiptDialog extends StatelessWidget {
  const TransactionReceiptDialog({super.key, required this.receipt});

  final Json receipt;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(transactionLabel(receipt['transactionType'])),
    scrollable: true,
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText('Reçu : ${receipt['id']}'),
          Text(timestamp(receipt['createdAt'])),
          const SizedBox(height: 12),
          Text('De : ${(receipt['sendingPerson'] as Json?)?['name'] ?? '—'}'),
          Text('À : ${(receipt['receivingPerson'] as Json?)?['name'] ?? '—'}'),
          Text(
            'Montant électronique : ${money(receipt['transactionAmount'], receipt['transactionCurrency'])}',
          ),
          if (receipt['cashAmount'] != null)
            Text(
              'Espèces : ${money(receipt['cashAmount'], receipt['cashCurrency'])}',
            ),
          Text('Frais : ${money(receipt['fees'], receipt['feeCurrency'])}'),
          if (receipt['exchangeRate'] != null)
            Text('Taux : 1 USD = ${receipt['exchangeRate']} CDF'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
    ],
  );
}
