import 'package:flutter/material.dart';

import '../services/api_client.dart';

class AccountEditorDialog extends StatefulWidget {
  const AccountEditorDialog({
    super.key,
    required this.api,
    required this.role,
    this.operatorId,
    this.operators = const [],
    this.account,
  });

  final ApiClient api;
  final String role;
  final String? operatorId;
  final List<Json> operators;
  final Json? account;

  @override
  State<AccountEditorDialog> createState() => _AccountEditorDialogState();
}

class _AccountEditorDialogState extends State<AccountEditorDialog> {
  final _form = GlobalKey<FormState>();
  final _details = <String, dynamic>{};
  late String? _operatorId = widget.operatorId;
  bool get _editing => widget.account != null;
  String get _kind => switch (widget.role) {
    'admin' => 'administrateur',
    'agent' => 'agent',
    _ => 'client',
  };
  bool _busy = false;
  bool _uncertain = false;
  String? _error;

  Future<void> _save() async {
    final form = _form.currentState!;
    if (_busy || _uncertain || !form.validate()) return;
    form.save();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.request(
        _editing ? 'PATCH' : 'POST',
        _editing ? '/users/${widget.account!['id']}' : '/users',
        body: {
          if (!_editing) 'role': widget.role,
          if (!_editing) 'operatorId': _operatorId,
          ..._details,
        },
      );
      if (result is! Json ||
          result['id'] is! String ||
          result['name'] is! String) {
        throw const ApiError(
          'Le serveur a renvoyé un compte incomplet.',
          uncertain: true,
        );
      }
      if (mounted) Navigator.pop(context, result);
    } on ApiError catch (error) {
      if (!mounted) return;
      setState(() {
        _uncertain = error.uncertain;
        _error = error.uncertain
            ? '${error.message} Vérifiez le compte avant de réessayer.'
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
      title: Text(_editing ? 'Modifier le compte $_kind' : 'Ajouter un $_kind'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_editing && widget.operatorId == null) ...[
                DropdownButtonFormField<String>(
                  initialValue: _operatorId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Opérateur'),
                  items: [
                    for (final operator in widget.operators)
                      DropdownMenuItem(
                        value: operator['id'] as String,
                        child: Text(operator['name'] as String),
                      ),
                  ],
                  onChanged: _busy ? null : (value) => _operatorId = value,
                  validator: (value) =>
                      value == null ? 'Choisissez un opérateur.' : null,
                ),
                const SizedBox(height: 12),
              ],
              _field('name', 'Nom complet', maxLength: 120),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 90,
                    child: _field(
                      'countryNumberPrefix',
                      'Indicatif',
                      initial: '+243',
                      keyboard: TextInputType.phone,
                      validator: (value) =>
                          RegExp(r'^\+[1-9][0-9]{0,2}$').hasMatch(value)
                          ? null
                          : 'Ex. : +243',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _field(
                      'phoneNumber',
                      'Téléphone',
                      maxLength: 15,
                      keyboard: TextInputType.phone,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _field(
                'email',
                'E-mail (facultatif)',
                maxLength: 254,
                keyboard: TextInputType.emailAddress,
                optional: true,
              ),
              if (_error case final message?)
                Text(
                  message,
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

  Widget _field(
    String key,
    String label, {
    String? initial,
    int? maxLength,
    TextInputType? keyboard,
    bool optional = false,
    String? Function(String)? validator,
  }) => TextFormField(
    enabled: !_busy,
    initialValue: widget.account?[key] as String? ?? initial,
    maxLength: maxLength,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: label),
    validator: (text) {
      final value = text?.trim() ?? '';
      if (validator != null) return validator(value);
      if (!optional && value.isEmpty) return 'Champ obligatoire.';
      return null;
    },
    onSaved: (text) {
      final value = text?.trim() ?? '';
      if (value.isEmpty && _editing && key == 'email') {
        _details[key] = null;
      } else if (value.isEmpty) {
        _details.remove(key);
      } else {
        _details[key] = value;
      }
    },
  );
}
