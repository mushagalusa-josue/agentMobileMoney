import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/panel.dart';

class ConnectedSettingsPage extends StatelessWidget {
  const ConnectedSettingsPage({
    super.key,
    required this.operators,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onEdit,
  });

  final List<Json> operators;
  final bool loading;
  final String? error;
  final VoidCallback? onRefresh;
  final ValueChanged<String>? onEdit;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      const Text('Devises, taux de change et frais par opérateur'),
      const SizedBox(height: 12),
      if (loading) const LinearProgressIndicator(),
      if (error case final message?) ...[
        Text(message),
        OutlinedButton(onPressed: onRefresh, child: const Text('Actualiser')),
      ],
      if (operators.isEmpty && !loading && error == null)
        const Panel(child: Text('Aucun opérateur accessible.')),
      for (final operator in operators)
        Card(
          child: ListTile(
            title: Text(operator['name'] as String),
            trailing: const Icon(Icons.settings_outlined),
            onTap: onEdit == null
                ? null
                : () => onEdit!(operator['id'] as String),
          ),
        ),
    ],
  );
}
