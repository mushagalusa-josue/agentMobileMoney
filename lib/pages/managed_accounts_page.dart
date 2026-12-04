import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/account_editor_dialog.dart';
import '../widgets/operator_editor_dialog.dart';
import '../widgets/directory_filters_dialog.dart';

class ManagedAccountsPage extends StatefulWidget {
  const ManagedAccountsPage({
    super.key,
    required this.api,
    required this.user,
    required this.operators,
    this.onChanged,
  });

  final ApiClient api;
  final ApiUser user;
  final List<Json> operators;
  final VoidCallback? onChanged;

  @override
  State<ManagedAccountsPage> createState() => _ManagedAccountsPageState();
}

class _ManagedAccountsPageState extends State<ManagedAccountsPage> {
  String _role = 'agent';
  String _search = '';
  Map<String, String> _filters = {};
  bool get _operators => _role == 'operator';
  String get _kind => switch (_role) {
    'admin' => 'administrateur',
    'agent' => 'agent',
    'operator' => 'opérateur',
    _ => 'client',
  };
  Future<void> _filter() async {
    final filters = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => DirectoryFiltersDialog(
        initial: _filters,
        operators: widget.operators,
        forOperators: _operators,
        showOperator: _superAdmin,
      ),
    );
    if (filters != null && mounted)
      setState(() {
        _filters = filters;
        _accounts = _load();
      });
  }

  late var _accounts = _load();
  bool _busy = false;

  bool get _superAdmin => widget.user.role == 'superAdmin';

  Future<List<Json>> _load() =>
      widget.api.allPages(_operators ? '/operators' : '/users', {
        ..._filters,
        if (!_operators) 'role': _role,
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
        builder: (_) => _operators
            ? OperatorEditorDialog(api: widget.api, operator: account)
            : AccountEditorDialog(
                api: widget.api,
                role: _role,
                operatorId: _superAdmin ? null : widget.user.operatorId,
                operators: widget.operators,
                account: account,
              ),
      );
      if (mounted && result != null) {
        setState(() => _accounts = _load());
        widget.onChanged?.call();
      }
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
      await widget.api.request(
        'DELETE',
        '${_operators ? '/operators' : '/users'}/${account['id']}',
      );
      if (!mounted) return;
      setState(() => _accounts = _load());
      widget.onChanged?.call();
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
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: SegmentedButton<String>(
                    segments: [
                      if (_superAdmin)
                        const ButtonSegment(
                          value: 'operator',
                          label: Text('Opérateurs'),
                        ),
                      const ButtonSegment(
                        value: 'admin',
                        label: Text('Admins'),
                      ),
                      const ButtonSegment(
                        value: 'agent',
                        label: Text('Agents'),
                      ),
                      const ButtonSegment(
                        value: 'user',
                        label: Text('Clients'),
                      ),
                    ],
                    selected: {_role},
                    onSelectionChanged: _busy
                        ? null
                        : (selection) => setState(() {
                            _role = selection.single;
                            _filters = {};
                            _accounts = _load();
                          }),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _filter,
                    icon: const Icon(Icons.tune),
                    label: Text(
                      _filters.isEmpty
                          ? 'Filtres'
                          : 'Filtres (${_filters.length})',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextField(
                      maxLength: 120,
                      textInputAction: TextInputAction.search,
                      enabled: !_busy,
                      onSubmitted: (value) => setState(() {
                        _search = value.trim();
                        _accounts = _load();
                      }),
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        labelText: 'Rechercher',
                        prefixIcon: Icon(Icons.search),
                        counterText: '',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_role != 'user' || _superAdmin) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.person_add_outlined),
                label: Text('Ajouter un $_kind'),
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
                      if (_operators)
                        '${account['country']} · ${(account['specificNumbers'] as List? ?? []).join(', ')}',
                      if (!_operators)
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
