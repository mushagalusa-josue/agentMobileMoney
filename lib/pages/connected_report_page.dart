import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/api_client.dart';
import '../services/connected_report.dart';
import '../services/server_money.dart';
import '../widgets/panel.dart';
import '../widgets/history_filters_dialog.dart';
import '../services/history_filter_options.dart';

class ConnectedReportPage extends StatefulWidget {
  const ConnectedReportPage({
    super.key,
    required this.api,
    required this.includeAdjustments,
    required this.busy,
    required this.run,
    required this.user,
    required this.operators,
  });

  final ApiClient api;
  final ApiUser user;
  final List<Json> operators;
  final bool includeAdjustments;
  final bool busy;
  final Future<void> Function(Future<void> Function()) run;

  @override
  State<ConnectedReportPage> createState() => _ConnectedReportPageState();
}

class _ConnectedReportPageState extends State<ConnectedReportPage> {
  final HistoryFilterOptions _filterNames = {};
  Map<String, String> _transactionFilters = {};
  Map<String, String> _adjustmentFilters = {};
  Future<void> _filter({bool adjustments = false}) async {
    final selected = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => HistoryFiltersDialog(
        initial: adjustments ? _adjustmentFilters : _transactionFilters,
        adjustments: adjustments,
        showDates: false,
        loadNames: () async {
          final names = await loadHistoryFilterOptions(
            api: widget.api,
            user: widget.user,
            adjustments: adjustments,
            operators: widget.operators,
          );
          _filterNames.addAll(names);
          return names;
        },
      ),
    );
    if (selected != null && mounted)
      setState(() {
        if (adjustments) {
          _adjustmentFilters = selected;
        } else {
          _transactionFilters = selected;
        }
      });
  }

  DateTime _reportDate = DateTime.now();

  Future<void> _export() => widget.run(() async {
    final date = _reportDate;
    final filters = dayFilters(date);
    final pages = await Future.wait([
      widget.api.allPages(transactionsPath, {
        ..._transactionFilters,
        ...filters,
      }),
      if (widget.includeAdjustments)
        widget.api.allPages(adjustmentsPath, {
          ..._adjustmentFilters,
          ...filters,
        }),
    ]);
    final bytes = await connectedReport(
      date,
      pages.first,
      adjustments: widget.includeAdjustments ? pages[1] : null,
      filterSummary: [
        if (_transactionFilters.isNotEmpty)
          'Transactions : ${_transactionFilters.entries.map((e) => _filterLabel(e.key, e.value)).join(', ')}',
        if (_adjustmentFilters.isNotEmpty)
          'Réapprovisionnements : ${_adjustmentFilters.entries.map((e) => _filterLabel(e.key, e.value)).join(', ')}',
      ].join(' / '),
    );
    if (!mounted) return;
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'mobifloat-${dayLabel(date).replaceAll('/', '-')}.pdf',
    );
  });

  String _filterLabel(String key, String value) {
    if (key == 'transactionType') return transactionLabel(value);
    if (key == 'target') return adjustmentTargets[value] ?? value;
    if (key == 'adjustmentType')
      return value == 'positive' ? 'Réapprovisionnement' : 'Rappel';
    if (key == 'operatorId')
      return widget.operators
                  .where((o) => o['id'] == value)
                  .firstOrNull?['name']
              as String? ??
          value;
    final label =
        {
          'currency': 'Devise',
          'sendingPersonId': 'Expéditeur',
          'receivingPersonId': 'Destinataire',
          'agentId': 'Agent',
          'userId': 'Auteur',
        }[key] ??
        key;
    return '$label : ${_filterNames[key]?[value] ?? value}';
  }

  Future<void> _pickReportDay() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _reportDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (mounted && selected != null) setState(() => _reportDate = selected);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        'Rapport journalier',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      Panel(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.busy ? null : _pickReportDay,
              icon: const Icon(Icons.calendar_today),
              label: Text(dayLabel(_reportDate)),
            ),
            OutlinedButton.icon(
              onPressed: widget.busy ? null : () => _filter(),
              icon: const Icon(Icons.tune),
              label: Text(
                'Transactions : filtres (${_transactionFilters.length})',
              ),
            ),
            if (widget.includeAdjustments)
              OutlinedButton.icon(
                onPressed: widget.busy
                    ? null
                    : () => _filter(adjustments: true),
                icon: const Icon(Icons.tune),
                label: Text(
                  'Réapprovisionnements : filtres (${_adjustmentFilters.length})',
                ),
              ),
            if (_transactionFilters.isNotEmpty || _adjustmentFilters.isNotEmpty)
              TextButton(
                onPressed: widget.busy
                    ? null
                    : () => setState(() {
                        _transactionFilters = {};
                        _adjustmentFilters = {};
                      }),
                child: const Text('Effacer les filtres'),
              ),
            FilledButton.icon(
              onPressed: widget.busy ? null : _export,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Exporter le rapport'),
            ),
          ],
        ),
      ),
    ],
  );
}
