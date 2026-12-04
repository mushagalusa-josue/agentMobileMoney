import 'package:flutter/material.dart';
import '../services/api_client.dart';

class OperatorEditorDialog extends StatefulWidget {
  const OperatorEditorDialog({super.key, required this.api, this.operator});
  final ApiClient api;
  final Json? operator;
  @override
  State<OperatorEditorDialog> createState() => _OperatorEditorDialogState();
}

class _OperatorEditorDialogState extends State<OperatorEditorDialog> {
  final _form = GlobalKey<FormState>();
  final Json _values = {};
  final _amounts = {
    for (final key in [
      'cashInUsd',
      'cashInCdf',
      'balanceInUsd',
      'balanceInCdf',
    ])
      key: TextEditingController(),
  };
  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _busy = false;
  bool _uncertain = false;
  String? _error;
  Future<void> _save() async {
    if (_busy || _uncertain || !_form.currentState!.validate()) return;
    _values.clear();
    _form.currentState!.save();
    for (final group in {
      'realInitialCash': ['cashInUsd', 'cashInCdf'],
      'electronicInitialBalance': ['balanceInUsd', 'balanceInCdf'],
    }.entries) {
      if (_amounts[group.value.first]!.text.trim().isNotEmpty)
        _values[group.key] = {
          for (final key in group.value)
            key: num.parse(_amounts[key]!.text.trim().replaceAll(',', '.')),
        };
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.request(
        widget.operator == null ? 'POST' : 'PATCH',
        widget.operator == null
            ? '/operators'
            : '/operators/${widget.operator!['id']}',
        body: _values,
      );
      if (result is! Json || result['id'] is! String) {
        throw const ApiError('Réponse du serveur incomplète.', uncertain: true);
      }
      if (mounted) Navigator.pop(context, result);
    } on ApiError catch (error) {
      if (mounted)
        setState(() {
          _uncertain = error.uncertain;
          _error = error.uncertain
              ? '${error.message} Vérifiez la liste avant de réessayer.'
              : error.message;
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(
        widget.operator == null
            ? 'Ajouter un opérateur'
            : 'Modifier l’opérateur',
      ),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in {
                'name': 'Nom',
                'country': 'Pays',
              }.entries) ...[
                TextFormField(
                  enabled: !_busy,
                  initialValue: widget.operator?[entry.key] as String?,
                  maxLength: entry.key == 'name' ? 120 : 100,
                  decoration: InputDecoration(labelText: entry.value),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Champ obligatoire.'
                      : null,
                  onSaved: (value) => _values[entry.key] = value!.trim(),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                enabled: !_busy,
                initialValue:
                    (widget.operator?['specificNumbers'] as List? ?? []).join(
                      ', ',
                    ),
                decoration: const InputDecoration(
                  labelText: 'Préfixes téléphoniques',
                  helperText: 'Deux chiffres par préfixe, ex. : 97, 98, 99',
                ),
                validator: (value) {
                  final parts = (value ?? '')
                      .split(',')
                      .map((v) => v.trim())
                      .toList();
                  return parts.any((v) => !RegExp(r'^\d{2}$').hasMatch(v)) ||
                          parts.toSet().length != parts.length
                      ? 'Saisissez des préfixes uniques à deux chiffres.'
                      : null;
                },
                onSaved: (value) => _values['specificNumbers'] = value!
                    .split(',')
                    .map((v) => v.trim())
                    .toList(),
              ),
              for (final group in {
                'realInitialCash': ['cashInUsd', 'cashInCdf'],
                'electronicInitialBalance': ['balanceInUsd', 'balanceInCdf'],
              }.entries) ...[
                const SizedBox(height: 16),
                Text(
                  group.key == 'realInitialCash'
                      ? 'Balance physique initiale'
                      : 'Balance électronique initiale',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (widget.operator?[group.key] != null)
                  const Text(
                    'Déjà initialisée. Les mouvements se font par réapprovisionnement.',
                  )
                else ...[
                  const Text(
                    'Facultatif. Renseigner les deux devises pour initialiser une seule fois.',
                  ),
                  for (final key in group.value)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextFormField(
                        controller: _amounts[key],
                        enabled: !_busy,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: key.endsWith('Usd') ? 'USD' : 'CDF',
                        ),
                        validator: (text) {
                          if (group.value.every(
                            (key) => _amounts[key]!.text.trim().isEmpty,
                          ))
                            return null;
                          final value = num.tryParse(
                            (text ?? '').trim().replaceAll(',', '.'),
                          );
                          return value == null ||
                                  !value.isFinite ||
                                  value < 0 ||
                                  value >= 1000000000000
                              ? 'Saisissez un montant positif ou zéro.'
                              : null;
                        },
                      ),
                    ),
                ],
              ],
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
        FilledButton(
          onPressed: _busy || _uncertain ? null : _save,
          child: Text(_busy ? 'Enregistrement…' : 'Enregistrer'),
        ),
      ],
    ),
  );
}
