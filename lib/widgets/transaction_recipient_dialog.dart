import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import '../services/transaction_recipients.dart';

class TransactionRecipientDialog extends StatefulWidget {
  const TransactionRecipientDialog({
    super.key,
    required this.api,
    required this.user,
  });

  final ApiClient api;
  final ApiUser user;

  @override
  State<TransactionRecipientDialog> createState() =>
      _TransactionRecipientDialogState();
}

class _TransactionRecipientDialogState
    extends State<TransactionRecipientDialog> {
  final _search = TextEditingController();
  final _identifier = TextEditingController();
  bool _manual = false;
  late Future<List<TransactionRecipient>> _recipients =
      loadTransactionRecipients(widget.api, widget.user);
  bool get _agent => widget.user.role == 'agent';

  @override
  void dispose() {
    _search.dispose();
    _identifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_agent ? 'Choisir un client' : 'Choisir un agent'),
    scrollable: true,
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_manual)
            TextField(
              controller: _identifier,
              decoration: const InputDecoration(
                labelText: 'Identifiant partagé (UUID)',
              ),
              onChanged: (_) => setState(() {}),
            )
          else ...[
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                labelText: 'Rechercher dans mon historique',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
            FutureBuilder<List<TransactionRecipient>>(
              future: _recipients,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  );
                }
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => setState(
                      () => _recipients = loadTransactionRecipients(
                        widget.api,
                        widget.user,
                      ),
                    ),
                    child: const Text('Réessayer de charger l’historique'),
                  );
                }
                final query = _search.text.trim().toLowerCase();
                final matches = snapshot.data!
                    .where((item) => item.name.toLowerCase().contains(query))
                    .toList();
                if (matches.isEmpty)
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Aucun destinataire trouvé dans votre historique.',
                    ),
                  );
                return SizedBox(
                  height: 220,
                  child: ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (_, index) {
                      final item = matches[index];
                      return ListTile(
                        title: Text(item.name),
                        subtitle: Text(
                          'Identifiant se terminant par ${item.id.substring(item.id.length - 6)}',
                        ),
                        onTap: () => Navigator.pop(context, item),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
      if (_manual)
        FilledButton(
          onPressed:
              uuidPattern.hasMatch(_identifier.text.trim()) &&
                  _identifier.text.trim() != widget.user.id
              ? () => Navigator.pop(context, (
                  id: _identifier.text.trim(),
                  name: 'Destinataire par identifiant',
                ))
              : null,
          child: const Text('Sélectionner'),
        )
      else
        TextButton(
          onPressed: () => setState(() => _manual = true),
          child: const Text('Premier transfert : utiliser un identifiant'),
        ),
    ],
  );
}
