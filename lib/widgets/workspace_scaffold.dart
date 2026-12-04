import 'package:flutter/material.dart';

import 'brand.dart';

class WorkspaceScaffold extends StatelessWidget {
  const WorkspaceScaffold({
    super.key,
    required this.index,
    required this.onSelect,
    required this.busy,
    required this.onSignOut,
    required this.children,
    this.transactionLabel,
    this.onTransaction,
    this.showSettings = false,
    this.showReports = true,
    this.showClients = false,
    this.showAgents = false,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final bool busy;
  final VoidCallback onSignOut;
  final List<Widget> children;
  final String? transactionLabel;
  final VoidCallback? onTransaction;
  final bool showSettings;
  final bool showReports;
  final bool showClients;
  final bool showAgents;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Brand(),
      actions: [
        if (transactionLabel != null)
          IconButton(
            tooltip: transactionLabel,
            onPressed: busy ? null : onTransaction,
            icon: const Icon(Icons.add_circle_outline),
          ),
        IconButton(
          tooltip: 'Se déconnecter',
          onPressed: busy ? null : onSignOut,
          icon: const Icon(Icons.logout),
        ),
      ],
      bottom: busy
          ? const PreferredSize(
              preferredSize: Size.fromHeight(3),
              child: LinearProgressIndicator(),
            )
          : null,
    ),
    bottomNavigationBar: _navigationBar(context),
    body: SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: SizedBox.expand(
            child: IndexedStack(index: index, children: children),
          ),
        ),
      ),
    ),
  );

  Widget _navigationBar(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width / children.length <
        MediaQuery.textScalerOf(context).scale(115);
    return DefaultTextStyle.merge(
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: onSelect,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            label: compact ? 'Accueil' : 'Tableau de bord',
            tooltip: 'Tableau de bord',
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long),
            label: compact ? 'Opérations' : 'Transactions',
            tooltip: 'Transactions',
          ),
          if (showReports)
            const NavigationDestination(
              icon: Icon(Icons.picture_as_pdf_outlined),
              label: 'Rapport',
            ),
          if (showClients)
            const NavigationDestination(
              icon: Icon(Icons.people_outline),
              label: 'Clients',
            ),
          if (showAgents)
            const NavigationDestination(
              icon: Icon(Icons.badge_outlined),
              label: 'Utilisateurs',
            ),
          if (showSettings)
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'Paramètres',
            ),
        ],
      ),
    );
  }
}
