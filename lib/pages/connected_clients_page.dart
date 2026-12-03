import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/transaction_recipients.dart';
import '../widgets/account_editor_dialog.dart';

typedef _ClientDirectory = ({
  List<TransactionRecipient> history,
  List<Json> accounts,
});

class ConnectedClientsPage extends StatefulWidget {
  const ConnectedClientsPage({
    super.key,
    required this.api,
    required this.user,
    required this.created,
    required this.revision,
    required this.onCreate,
    required this.onDeposit,
  });

  final ApiClient api;
  final ApiUser user;
  final List<TransactionRecipient> created;
  final int revision;
  final VoidCallback? onCreate;
  final ValueChanged<TransactionRecipient?>? onDeposit;

  @override
  State<ConnectedClientsPage> createState() => _ConnectedClientsPageState();
}

class _ConnectedClientsPageState extends State<ConnectedClientsPage> {
  late var _history = _load();
  String _query = '';

  bool _editing = false;

  Future<_ClientDirectory> _load() async {
    final history = await loadTransactionRecipients(widget.api, widget.user);
    final accounts = await widget.api.allPages('/users', {'role': 'user'});
    return (history: history, accounts: accounts);
  }

  Future<void> _edit(Json account) async {
    if (_editing) return;
    setState(() => _editing = true);
    try {
      final updated = await showDialog<Json>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountEditorDialog(
          api: widget.api,
          role: 'user',
          account: account,
        ),
      );
      if (mounted && updated != null) setState(() => _history = _load());
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  @override
  void didUpdateWidget(ConnectedClientsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision) _history = _load();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Clients', style: Theme.of(context).textTheme.headlineMedium),
      const Text('Clients de votre historique et comptes que vous avez créés.'),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: widget.onCreate,
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Ajouter un client'),
          ),
          OutlinedButton.icon(
            onPressed: widget.onDeposit == null
                ? null
                : () => widget.onDeposit!(null),
            icon: const Icon(Icons.add),
            label: const Text('Dépôt client'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        decoration: const InputDecoration(
          labelText: 'Rechercher par nom',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (value) =>
            setState(() => _query = value.trim().toLowerCase()),
      ),
      const SizedBox(height: 12),
      FutureBuilder<_ClientDirectory>(
        future: _history,
        builder: (context, snapshot) {
          final editable = {
            for (final account in snapshot.data?.accounts ?? <Json>[])
              account['id'] as String: account,
          };
          final clients =
              {
                    for (final client
                        in snapshot.data?.history ?? <TransactionRecipient>[])
                      client.id: client,
                    for (final client in widget.created) client.id: client,
                    for (final account in editable.entries)
                      account.key: (
                        id: account.key,
                        name: account.value['name'] as String,
                      ),
                  }.values
                  .where((client) => client.name.toLowerCase().contains(_query))
                  .toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (snapshot.connectionState != ConnectionState.done)
                const LinearProgressIndicator()
              else if (snapshot.hasError)
                TextButton(
                  onPressed: () => setState(() => _history = _load()),
                  child: const Text(
                    'Réessayer de charger les clients de l’historique',
                  ),
                )
              else if (clients.isEmpty)
                const Text('Aucun client trouvé.'),
              for (final client in clients)
                Card(
                  child: ListTile(
                    title: Text(client.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (editable[client.id] case final account?)
                          IconButton(
                            tooltip: 'Modifier',
                            onPressed: _editing ? null : () => _edit(account),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        TextButton(
                          onPressed: widget.onDeposit == null
                              ? null
                              : () => widget.onDeposit!(client),
                          child: const Text('Déposer'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}
