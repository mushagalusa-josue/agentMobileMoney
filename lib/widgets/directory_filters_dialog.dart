import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/server_money.dart';

class DirectoryFiltersDialog extends StatefulWidget {
  const DirectoryFiltersDialog({
    super.key,
    required this.initial,
    required this.operators,
    this.forOperators = false,
    this.showOperator = true,
  });
  final Map<String, String> initial;
  final List<Json> operators;
  final bool forOperators;
  final bool showOperator;
  @override
  State<DirectoryFiltersDialog> createState() => _DirectoryFiltersDialogState();
}

class _DirectoryFiltersDialogState extends State<DirectoryFiltersDialog> {
  late final _filters = {...widget.initial};
  Future<void> _dates() async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _filters['from'] == null
          ? null
          : DateTimeRange(
              start: DateTime.parse(_filters['from']!).toLocal(),
              end: DateTime.parse(_filters['to']!).toLocal(),
            ),
    );
    if (dates != null && mounted)
      setState(() {
        _filters['from'] = dayFilters(dates.start)['from']!;
        _filters['to'] = dayFilters(dates.end)['to']!;
      });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Filtres'),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showOperator && !widget.forOperators) ...[
            DropdownButtonFormField<String>(
              initialValue: _filters['operatorId'] ?? '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Opérateur'),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Tous les opérateurs'),
                ),
                for (final operator in widget.operators)
                  DropdownMenuItem(
                    value: operator['id'] as String,
                    child: Text(
                      operator['name'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value == '') {
                  _filters.remove('operatorId');
                } else {
                  _filters['operatorId'] = value!;
                }
              },
            ),
            const SizedBox(height: 12),
          ],
          if (widget.forOperators) ...[
            TextFormField(
              initialValue: _filters['country'],
              decoration: const InputDecoration(labelText: 'Pays'),
              onChanged: (value) {
                if (value.trim().isEmpty) {
                  _filters.remove('country');
                } else {
                  _filters['country'] = value.trim();
                }
              },
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: _dates,
            icon: const Icon(Icons.date_range),
            label: Text(
              _filters['from'] == null
                  ? 'Date de création'
                  : '${dayLabel(DateTime.parse(_filters['from']!).toLocal())} – ${dayLabel(DateTime.parse(_filters['to']!).toLocal())}',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, <String, String>{}),
        child: const Text('Effacer'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _filters),
        child: const Text('Appliquer'),
      ),
    ],
  );
}
