import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/panel.dart';
import '../widgets/operator_settings_dialog.dart';

class ConnectedSettingsPage extends StatelessWidget {
  const ConnectedSettingsPage({
    super.key,
    required this.operators,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onEdit,
    this.direct = false,
    this.settings,
    this.onSave,
  });

  final List<Json> operators;
  final bool direct;
  final Json? settings;
  final Future<void> Function(Json)? onSave;
  final bool loading;
  final String? error;
  final VoidCallback? onRefresh;
  final ValueChanged<String>? onEdit;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Paramètres', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(
        direct
            ? 'Devises, taux de change et frais de votre opérateur'
            : 'Devises, taux de change et frais par opérateur',
      ),
      const SizedBox(height: 12),
      if (loading) const LinearProgressIndicator(),
      if (error case final message?) ...[
        Text(message),
        OutlinedButton(onPressed: onRefresh, child: const Text('Actualiser')),
      ],
      if (direct && !loading && settings != null)
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: OperatorSettingsDialog(
              key: ValueKey(settings),
              settings: settings!,
              inline: true,
              onSave: onSave,
            ),
          ),
        ),
      if (operators.isEmpty &&
          !loading &&
          error == null &&
          (!direct || settings == null))
        const Panel(child: Text('Aucun opérateur accessible.')),
      if (!direct)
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
