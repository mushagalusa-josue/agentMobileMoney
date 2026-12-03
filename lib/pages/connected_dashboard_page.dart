import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import '../widgets/dashboard_cards.dart';
import '../widgets/panel.dart';

class ConnectedDashboardPage extends StatelessWidget {
  const ConnectedDashboardPage({
    super.key,
    required this.user,
    required this.dashboard,
    required this.settings,
    required this.busy,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onTransaction,
    required this.onCreateClient,
    required this.onAdjust,
    required this.onReceipt,
  });

  final ApiUser user;
  final Json? dashboard;
  final Json? settings;
  final bool busy;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;
  final VoidCallback onTransaction;
  final VoidCallback onCreateClient;
  final ValueChanged<String> onAdjust;
  final ValueChanged<String> onReceipt;

  bool get _canTransact => user.role == 'agent' || user.role == 'user';

  @override
  Widget build(BuildContext context) {
    final dashboard = this.dashboard;
    final activity = dashboard?['activity'] as Json? ?? {};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Tableau de bord',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text('${user.name} · ${user.roleLabel}'),
        if (_canTransact) SelectableText('Votre UUID : ${user.id}'),
        if (_canTransact && user.operatorId != null)
          SelectableText('Opérateur : ${user.operatorId}'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: busy || loading ? null : onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Actualiser'),
            ),
            if (_canTransact)
              FilledButton.icon(
                onPressed: busy ? null : onTransaction,
                icon: const Icon(Icons.add),
                label: Text(
                  user.role == 'agent' ? 'Dépôt client' : 'Demander un retrait',
                ),
              ),
            if (user.role == 'agent')
              OutlinedButton.icon(
                onPressed: busy ? null : onCreateClient,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Ajouter un client'),
              ),
          ],
        ),
        if (user.role == 'agent')
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Le client initie les retraits depuis son propre compte.',
            ),
          ),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (dashboard != null) ...[
          const SizedBox(height: 12),
          if (user.role == 'agent') ...[
            BalanceCard('Caisse physique', dashboard['agentCashBalance']),
            BalanceCard(
              'Float électronique',
              dashboard['agentElectronicBalance'],
            ),
          ] else if (user.role == 'user')
            BalanceCard('Portefeuille client', dashboard['userBalance'])
          else if (user.manages)
            for (final operator in rows(dashboard['operators']))
              OperatorBalanceCard(operator, onAdjust: busy ? null : onAdjust),
          if (settings case final settings?)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Devises autorisées : ${(settings['allowedCurrencies'] as List? ?? []).join(', ')}',
                  ),
                  Text(
                    settings['exchangeRate'] == null
                        ? 'Taux de change à configurer'
                        : 'Taux : 1 USD = ${settings['exchangeRate']} CDF',
                  ),
                  Text(
                    'Frais de dépôt : 0 % · Retrait : ${settings['clientWithdrawFee']} %',
                  ),
                  Text(
                    'Frais de transfert : ${settings['clientToClientTransactionFee']} %',
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Activité récente',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (rows(activity['recentOperations']).isEmpty)
            const Text('Aucune activité récente.'),
          for (final item in rows(activity['recentOperations']))
            DashboardActivityTile(item, onReceipt: busy ? null : onReceipt),
        ],
      ],
    );
  }
}
