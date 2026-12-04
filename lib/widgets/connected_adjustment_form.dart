import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';

class ConnectedAdjustmentForm extends StatefulWidget {
  const ConnectedAdjustmentForm({
    super.key,
    required this.api,
    this.operator,
    this.operators = const [],
    this.agents = const [],
  });

  final ApiClient api;
  final String? operator;
  final List<Json> operators;
  final List<Json> agents;

  @override
  State<ConnectedAdjustmentForm> createState() =>
      _ConnectedAdjustmentFormState();
}

class _ConnectedAdjustmentFormState extends State<ConnectedAdjustmentForm> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  late String? _operator = widget.operator;
  late List<Json> _agents = widget.agents;
  bool _loadingAgents = false;
  bool get _disabled => _busy || _operator == null || _loadingAgents;
  Future<void> _chooseOperator(String? value) async {
    setState(() {
      _operator = value;
      _agent = null;
      _agents = [];
      _loadingAgents = true;
      _error = null;
    });
    try {
      final agents = await widget.api.allPages('/agents', {
        'operatorId': value!,
      });
      if (mounted && _operator == value) setState(() => _agents = agents);
    } on ApiError catch (error) {
      if (mounted)
        setState(() {
          _error = error.message;
          _operator = null;
        });
    } finally {
      if (mounted) setState(() => _loadingAgents = false);
    }
  }

  String _target = 'realActualCash';
  String _currency = 'CDF';
  String? _agent;
  bool _busy = false;
  bool _uncertain = false;
  String? _error;

  bool get _forAgent => _target.startsWith('agent');

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_disabled || _uncertain || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final receipt = await widget.api.request(
        'POST',
        adjustmentsPath,
        body: {
          'operatorId': _operator,
          if (_forAgent) 'agentId': _agent,
          'target': _target,
          'adjustmentType': 'positive',
          'adjustmentAmount': parseAmount(_amount.text)!,
          'currency': _currency,
          'reason': _reason.text.trim(),
        },
      );
      if (receipt is! Json || receipt['id'] is! String) {
        throw const ApiError('Réponse du serveur incomplète.', uncertain: true);
      }
      if (mounted) Navigator.pop(context, receipt);
    } on ApiError catch (error) {
      if (!mounted) return;
      setState(() {
        _uncertain = error.uncertain;
        _error = _uncertain
            ? '${error.message} Vérifiez l’historique du serveur avant toute nouvelle saisie.'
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
      title: const Text('Réapprovisionner'),
      scrollable: true,
      content: SizedBox(
        width: 425,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.operator == null || widget.operators.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey('operator-$_operator'),
                  initialValue: _operator,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Opérateur',
                    helperText: widget.operators.isEmpty
                        ? 'Créez un opérateur dans Utilisateurs.'
                        : null,
                  ),
                  items: [
                    for (final operator in widget.operators)
                      DropdownMenuItem(
                        value: operator['id'] as String,
                        child: Text(operator['name'] as String),
                      ),
                  ],
                  onChanged: _busy || _loadingAgents || _uncertain
                      ? null
                      : _chooseOperator,
                  validator: (value) =>
                      value == null ? 'Choisissez un opérateur.' : null,
                ),
                const SizedBox(height: 12),
              ],
              if (_loadingAgents) const LinearProgressIndicator(),
              DropdownButtonFormField<String>(
                initialValue: _target,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Solde à réapprovisionner',
                ),
                items: [
                  for (final item in adjustmentTargets.entries)
                    DropdownMenuItem(value: item.key, child: Text(item.value)),
                ],
                onChanged: _disabled
                    ? null
                    : (value) => setState(() => _target = value!),
              ),
              if (_forAgent) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('agent-$_operator'),
                  initialValue: _agent,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Agent'),
                  items: [
                    for (final agent in _agents)
                      DropdownMenuItem(
                        value: agent['id'] as String,
                        child: Text(
                          '${agent['name']} · ${agent['phoneNumber'] ?? ''}',
                        ),
                      ),
                  ],
                  onChanged: _disabled ? null : (value) => _agent = value,
                  validator: (value) =>
                      value == null ? 'Sélectionnez un agent.' : null,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Source : réserve de l’opérateur dans la même devise.',
                ),
              ] else ...[
                const SizedBox(height: 8),
                const Text('Source : fonds externes.'),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'Devise'),
                items: [
                  for (final code in moneyCurrencies)
                    DropdownMenuItem(value: code, child: Text(code)),
                ],
                onChanged: _disabled ? null : (value) => _currency = value!,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                enabled: !_disabled,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Montant'),
                validator: (value) => parseAmount(value ?? '') == null
                    ? 'Saisissez un montant positif valide.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                enabled: !_disabled,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'Motif'),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Saisissez un motif.' : null,
              ),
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
          onPressed: _disabled || _uncertain ? null : _submit,
          child: const Text('Confirmer'),
        ),
      ],
    ),
  );
}
