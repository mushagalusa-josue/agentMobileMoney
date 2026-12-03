import 'package:flutter/material.dart';

import '../services/history_filter_options.dart';
import '../services/server_money.dart';

class HistoryFiltersDialog extends StatefulWidget {
  const HistoryFiltersDialog({
    super.key,
    required this.initial,
    required this.loadNames,
    this.adjustments = false,
  });

  final Map<String, String> initial;
  final Future<HistoryFilterOptions> Function() loadNames;
  final bool adjustments;

  @override
  State<HistoryFiltersDialog> createState() => _HistoryFiltersDialogState();
}

class _HistoryFiltersDialogState extends State<HistoryFiltersDialog> {
  static const _labels = {
    'operatorId': 'Opérateur',
    'agentId': 'Agent',
    'userId': 'Auteur',
    'sendingPersonId': 'Expéditeur',
    'receivingPersonId': 'Destinataire',
  };
  late final _selected = {
    for (final key in _labels.keys) key: widget.initial[key] ?? '',
  };
  late final _search = TextEditingController(text: widget.initial['search']);
  late var _names = widget.loadNames();
  String get _typeKey =>
      widget.adjustments ? 'adjustmentType' : 'transactionType';
  late String _type = widget.initial[_typeKey] ?? '';
  late String _target = widget.initial['target'] ?? '';
  late String _currency = widget.initial['currency'] ?? '';
  late DateTimeRange? _dates = widget.initial['from'] == null
      ? null
      : DateTimeRange(
          start: DateTime.parse(widget.initial['from']!).toLocal(),
          end: DateTime.parse(widget.initial['to']!).toLocal(),
        );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _dates,
    );
    if (mounted && dates != null) setState(() => _dates = dates);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.adjustments
          ? 'Filtres des réapprovisionnements'
          : 'Filtres des transactions',
    ),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _select('Type', _type, {
            '': 'Tous les types',
            if (widget.adjustments) ...{
              'positive': 'Réapprovisionnement',
              'negative': 'Rappel',
            } else
              ...transactionTypes,
          }, (value) => _type = value!),
          if (widget.adjustments) ...[
            const SizedBox(height: 12),
            _select('Solde', _target, {
              '': 'Tous les soldes',
              ...adjustmentTargets,
            }, (value) => _target = value!),
          ],
          const SizedBox(height: 12),
          _select('Devise', _currency, {
            '': 'Toutes les devises',
            for (final code in moneyCurrencies) code: code,
          }, (value) => _currency = value!),
          const SizedBox(height: 12),
          FutureBuilder<HistoryFilterOptions>(
            future: _names,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() => _names = widget.loadNames()),
                  child: const Text('Réessayer de charger les noms'),
                );
              }
              return Column(
                children: [
                  for (final entry in snapshot.data!.entries) ...[
                    _select(_labels[entry.key]!, _selected[entry.key]!, {
                      '': 'Tous',
                      ...entry.value,
                      if (_selected[entry.key]!.isNotEmpty &&
                          !entry.value.containsKey(_selected[entry.key]))
                        _selected[entry.key]!: 'Sélection actuelle',
                    }, (value) => _selected[entry.key] = value!),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
          if (widget.adjustments) ...[
            TextFormField(
              controller: _search,
              decoration: const InputDecoration(labelText: 'Motif'),
              maxLength: 120,
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: _pickDates,
            icon: const Icon(Icons.date_range),
            label: Text(
              _dates == null
                  ? 'Choisir une période'
                  : '${dayLabel(_dates!.start)} – ${dayLabel(_dates!.end)}',
            ),
          ),
          if (_dates != null)
            TextButton(
              onPressed: () => setState(() => _dates = null),
              child: const Text('Effacer la période'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () {
          Navigator.pop(context, <String, String>{
            if (_type.isNotEmpty) _typeKey: _type,
            if (_target.isNotEmpty) 'target': _target,
            if (_currency.isNotEmpty) 'currency': _currency,
            for (final entry in _selected.entries)
              if (entry.value.isNotEmpty) entry.key: entry.value,
            if (widget.adjustments && _search.text.trim().isNotEmpty)
              'search': _search.text.trim(),
            if (_dates case final dates?) ...{
              'from': dayFilters(dates.start)['from']!,
              'to': dayFilters(dates.end)['to']!,
            },
          });
        },
        child: const Text('Appliquer'),
      ),
    ],
  );

  Widget _select(
    String label,
    String initial,
    Map<String, String> options,
    ValueChanged<String?> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: initial,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in options.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: changed,
  );
}
