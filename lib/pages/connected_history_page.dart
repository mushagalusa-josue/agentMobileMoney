import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/history_filter_options.dart';
import '../services/server_money.dart';
import '../widgets/history_filters_dialog.dart';
import '../widgets/panel.dart';

class ConnectedHistoryPage extends StatefulWidget {
  const ConnectedHistoryPage({
    super.key,
    required this.api,
    required this.revision,
    required this.onReceipt,
    required this.onError,
    required this.user,
    required this.operators,
    this.adjustments = false,
    this.onAdjust,
  });

  final ApiClient api;
  final int revision;
  final ValueChanged<String> onReceipt;
  final Future<void> Function(ApiError) onError;
  final bool adjustments;
  final VoidCallback? onAdjust;
  final ApiUser user;
  final List<Json> operators;

  @override
  State<ConnectedHistoryPage> createState() => _ConnectedHistoryPageState();
}

class _ConnectedHistoryPageState extends State<ConnectedHistoryPage> {
  static const _limit = 50;
  final _entries = <Json>[];
  Map<String, String> _filters = {};
  int _generation = 0;
  bool _loading = true;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void didUpdateWidget(ConnectedHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision) _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _entries.clear();
        _more = false;
      }
    });
    try {
      final added = await widget.api.page(
        widget.adjustments ? adjustmentsPath : transactionsPath,
        _filters,
        _entries.length,
        limit: _limit,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _entries.addAll(added);
        _more = added.length == _limit;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      if (error is ApiError) await widget.onError(error);
      if (mounted && generation == _generation) {
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Impossible de charger l’historique.',
        );
      }
    } finally {
      if (mounted && generation == _generation)
        setState(() => _loading = false);
    }
  }

  Future<void> _editFilters() async {
    final filters = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => HistoryFiltersDialog(
        initial: _filters,
        adjustments: widget.adjustments,
        loadNames: () => loadHistoryFilterOptions(
          api: widget.api,
          user: widget.user,
          adjustments: widget.adjustments,
          operators: widget.operators,
        ),
      ),
    );
    if (!mounted || filters == null) return;
    _filters = filters;
    await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            widget.adjustments ? 'Réapprovisionnements' : 'Transactions',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (widget.adjustments && widget.user.manages)
            FilledButton.icon(
              onPressed: widget.onAdjust,
              icon: const Icon(Icons.add),
              label: const Text('Réapprovisionner'),
            ),
          OutlinedButton.icon(
            onPressed: _editFilters,
            icon: const Icon(Icons.tune),
            label: const Text('Filtres'),
          ),
          if (_filters.isNotEmpty)
            TextButton(
              onPressed: () {
                _filters = {};
                _load(reset: true);
              },
              child: const Text('Effacer les filtres'),
            ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : () => _load(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (_filters.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            [
              if (_filters['transactionType'] case final type?)
                transactionLabel(type),
              if (_filters['adjustmentType'] case final type?)
                type == 'negative' ? 'Rappels' : 'Réapprovisionnements',
              if (_filters['target'] case final target?)
                adjustmentTargets[target] ?? target,
              if (_filters['search'] case final search?) search,
              if (_filters['currency'] case final code?) code,
              if (_filters['from'] case final from?)
                '${timestamp(from)} – ${timestamp(_filters['to'])}',
              if (_filters.containsKey('operatorId')) 'Opérateur filtré',
              if (_filters.containsKey('agentId')) 'Agent filtré',
              if (_filters.containsKey('userId')) 'Auteur filtré',
              if (_filters.containsKey('sendingPersonId')) 'Expéditeur filtré',
              if (_filters.containsKey('receivingPersonId'))
                'Destinataire filtré',
            ].join(' · '),
          ),
        ),
      if (_entries.isEmpty && !_loading && _error == null)
        Panel(
          child: Text(
            widget.adjustments ? 'Aucun mouvement.' : 'Aucune transaction.',
          ),
        ),
      for (final entry in _entries)
        if (widget.adjustments)
          Card(
            child: ListTile(
              title: Text(adjustmentTargets[entry['target']] ?? 'Ajustement'),
              subtitle: Text(
                [
                  entry['adjustmentType'] == 'negative'
                      ? 'Rappel'
                      : 'Réapprovisionnement',
                  timestamp(entry['createdAt']),
                  if (entry['reason'] case final String reason) reason,
                ].join(' · '),
              ),
              trailing: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width < 600 ? 115 : 240,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    money(entry['adjustmentAmount'], entry['currency']),
                  ),
                ),
              ),
            ),
          )
        else
          Card(
            child: ListTile(
              title: Text(transactionLabel(entry['transactionType'])),
              subtitle: Text(timestamp(entry['createdAt'])),
              trailing: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width < 600 ? 115 : 240,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    money(
                      entry['transactionAmount'],
                      entry['transactionCurrency'],
                    ),
                  ),
                ),
              ),
              onTap: () => widget.onReceipt(entry['id'] as String),
            ),
          ),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_error != null) ...[
        Text(_error!),
        TextButton(
          onPressed: () => _load(reset: _entries.isEmpty),
          child: const Text('Réessayer'),
        ),
      ] else if (_more)
        OutlinedButton(onPressed: _load, child: const Text('Charger la suite')),
    ],
  );
}
