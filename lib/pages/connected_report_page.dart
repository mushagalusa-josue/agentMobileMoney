import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/api_client.dart';
import '../services/connected_report.dart';
import '../services/server_money.dart';
import '../widgets/panel.dart';

class ConnectedReportPage extends StatefulWidget {
  const ConnectedReportPage({
    super.key,
    required this.api,
    required this.includeAdjustments,
    required this.busy,
    required this.run,
  });

  final ApiClient api;
  final bool includeAdjustments;
  final bool busy;
  final Future<void> Function(Future<void> Function()) run;

  @override
  State<ConnectedReportPage> createState() => _ConnectedReportPageState();
}

class _ConnectedReportPageState extends State<ConnectedReportPage> {
  DateTime _reportDate = DateTime.now();

  Future<void> _export() => widget.run(() async {
    final date = _reportDate;
    final filters = dayFilters(date);
    final pages = await Future.wait([
      widget.api.allPages(transactionsPath, filters),
      if (widget.includeAdjustments)
        widget.api.allPages(adjustmentsPath, filters),
    ]);
    final bytes = await connectedReport(
      date,
      pages.first,
      adjustments: widget.includeAdjustments ? pages[1] : null,
    );
    if (!mounted) return;
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'mobifloat-${dayLabel(date).replaceAll('/', '-')}.pdf',
    );
  });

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
            FilledButton.icon(
              onPressed: widget.busy ? null : _export,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Exporter toutes les transactions'),
            ),
          ],
        ),
      ),
    ],
  );
}
