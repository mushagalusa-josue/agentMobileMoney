import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/account_editor_dialog.dart';

class ManagedAccountsPage extends StatefulWidget {
  const ManagedAccountsPage({
    super.key,
    required this.api,
    required this.user,
    required this.operators,
  });

  final ApiClient api;
  final ApiUser user;
  final List<Json> operators;

  @override
  State<ManagedAccountsPage> createState() => _ManagedAccountsPageState();
}

class _ManagedAccountsPageState extends State<ManagedAccountsPage> {
  String _role = 'agent';
  String _search = '';
  late var _accounts = _load();
  bool _busy = false;

  bool get _superAdmin => widget.user.role == 'superAdmin';

  Future<List<Json>> _load() => widget.api.allPages('/users', {
    'role': _role,
    if (_search.isNotEmpty) 'search': _search,
    if (!_superAdmin && widget.user.operatorId != null)
      'operatorId': widget.user.operatorId!,
  });

  Future<void> _edit([Json? account]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await showDialog<Json>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AccountEditorDialog(
          api: widget.api,
          role: _role,
          operatorId: _superAdmin ? null : widget.user.operatorId,
          operators: widget.operators,
          account: account,
        ),
      );
      if (mounted && result != null) setState(() => _accounts = _load());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Json account) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Supprimer ${account['name']} ?'),
          content: const Text(
            'La suppression est définitive. Le serveur protège les comptes avec un solde ou des liens à conserver.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await widget.api.request('DELETE', '/users/${account['id']}');
      if (!mounted) return;
      setState(() => _accounts = _load());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Compte supprimé.')));
    } on ApiError catch (error) {
      if (mounted) {
        if (error.uncertain) setState(() => _accounts = _load());
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'agent', label: Text('Agents')),
                ButtonSegment(value: 'user', label: Text('Clients')),
              ],
              selected: {_role},
              onSelectionChanged: _busy
                  ? null
                  : (selection) => setState(() {
                      _role = selection.single;
                      _accounts = _load();
                    }),
            ),
            const SizedBox(height: 12),
            TextField(
              maxLength: 120,
              textInputAction: TextInputAction.search,
              enabled: !_busy,
              onSubmitted: (value) => setState(() {
                _search = value.trim();
                _accounts = _load();
              }),
              decoration: const InputDecoration(
                labelText: 'Rechercher par nom, téléphone ou e-mail',
                prefixIcon: Icon(Icons.search),
                counterText: '',
              ),
            ),
            if (_role == 'agent' || _superAdmin) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.person_add_outlined),
                label: Text(
                  _role == 'agent' ? 'Ajouter un agent' : 'Ajouter un client',
                ),
              ),
            ],
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder<List<Json>>(
          future: _accounts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error;
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      error is ApiError
                          ? error.message
                          : 'Chargement impossible.',
                    ),
                    TextButton(
                      onPressed: () => setState(() => _accounts = _load()),
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              );
            }
            final accounts = snapshot.data!;
            if (accounts.isEmpty)
              return const Center(child: Text('Aucun compte trouvé.'));
            return ListView.builder(
              itemCount: accounts.length,
              itemBuilder: (context, index) {
                final account = accounts[index];
                final operator = widget.operators
                    .where((item) => item['id'] == account['operatorId'])
                    .firstOrNull;
                return ListTile(
                  title: Text(account['name'] as String),
                  subtitle: Text(
                    [
                      '${account['countryNumberPrefix'] ?? ''} ${account['phoneNumber'] ?? ''}'
                          .trim(),
                      if (operator != null) operator['name'] as String,
                    ].join(' · '),
                  ),
                  trailing: PopupMenuButton<String>(
                    enabled: !_busy,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Modifier')),
                      PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                    ],
                    onSelected: (action) =>
                        action == 'edit' ? _edit(account) : _delete(account),
                  ),
                );
              },
            );
          },
        ),
      ),
    ],
  );
}
