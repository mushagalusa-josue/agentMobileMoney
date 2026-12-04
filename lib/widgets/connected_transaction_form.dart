import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import '../services/transaction_recipients.dart';
import 'transaction_recipient_dialog.dart';

class ConnectedTransactionForm extends StatefulWidget {
  const ConnectedTransactionForm({
    super.key,
    required this.api,
    required this.user,
    required this.settings,
    required this.pending,
    required this.verifySession,
    this.initialRecipient,
    this.initialType,
  });

  final ApiClient api;
  final ApiUser user;
  final Json settings;
  final Json? pending;
  final Future<bool> Function() verifySession;
  final TransactionRecipient? initialRecipient;
  final String? initialType;

  @override
  State<ConnectedTransactionForm> createState() =>
      _ConnectedTransactionFormState();
}

class _ConnectedTransactionFormState extends State<ConnectedTransactionForm> {
  final _form = GlobalKey<FormState>();
  late TransactionRecipient? _recipient = widget.pending == null
      ? widget.initialRecipient
      : null;
  late final _amount = TextEditingController(
    text: widget.pending?['transactionAmount']?.toString(),
  );
  final _password = TextEditingController();
  late final _currencies = [
    for (final code in moneyCurrencies)
      if ((widget.settings['allowedCurrencies'] as List? ?? []).contains(code))
        code,
  ];
  late Json? _pending = widget.pending;
  late String _electronic =
      widget.pending?['transactionCurrency'] as String? ?? _currencies.first;
  late String _cash = widget.pending?['cashCurrency'] as String? ?? _electronic;
  late bool _convert = _cash != _electronic;
  bool _busy = false;
  String? _error;

  bool get _deposit => widget.user.role == 'agent';
  late final String _type =
      widget.pending?['transactionType'] as String? ??
      widget.initialType ??
      (_deposit ? 'clientDeposit' : 'clientWithdraw');
  bool get _transfer => _type == 'clientToClientTransaction';
  num? get _rate => widget.settings['exchangeRate'] as num?;

  @override
  void dispose() {
    _amount.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_pending == null &&
        !_transfer &&
        _electronic != _cash &&
        (_rate == null || _rate! <= 0))
      return;
    final retry = _pending != null;
    final password = _password.text;
    _password.clear();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _pending ??= await widget.api.createPending(
        widget.user,
        receiver: _recipient!.id,
        type: _type,
        amount: parseAmount(_amount.text)!,
        currency: _electronic,
        cashCurrency: _transfer ? null : _cash,
      );
      final receipt = await widget.api.sendTransaction(_pending!, password);
      try {
        await widget.api.clearPending(widget.user);
      } catch (_) {
        // The server has already returned its receipt. The retained key is safe to retry.
      }
      if (mounted) Navigator.pop(context, receipt);
    } on ApiError catch (error) {
      if (error.status == 401 && !await widget.verifySession()) {
        if (mounted) Navigator.pop(context);
        return;
      }
      if (!retry &&
          !error.uncertain &&
          [400, 401, 403, 404].contains(error.status)) {
        try {
          await widget.api.clearPending(widget.user);
          _pending = null;
        } catch (_) {
          // Keep the pending record until local storage can be updated.
        }
      }
      if (!mounted) return;
      setState(() {
        _error = error.status == 401
            ? 'La confirmation a été refusée. Vérifiez le mot de passe de transaction.'
            : error.message;
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Impossible de terminer la confirmation. Réessayez.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = parseAmount(_amount.text);
    final locked = _busy || _pending != null;
    final hasRate = _rate != null && _rate! > 0;
    final needsRate = !_transfer && _electronic != _cash && !hasRate;
    final cash = amount == null || needsRate
        ? null
        : cashPreview(amount, _electronic, _cash, _rate);
    final percentage = _deposit
        ? 0
        : widget.settings[_transfer
                  ? 'clientToClientTransactionFee'
                  : 'clientWithdrawFee']
              as num?;
    final errorStyle = TextStyle(color: Theme.of(context).colorScheme.error);

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(transactionLabel(_type)),
        scrollable: true,
        content: SizedBox(
          width: 440,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_pending != null) ...[
                  const Text(
                    'Demande en attente. Ressaisissez le mot de passe pour reprendre la même opération.',
                  ),
                  const SizedBox(height: 12),
                ],
                FormField<TransactionRecipient>(
                  key: ValueKey(_type),
                  initialValue: _recipient,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (_) => _pending != null || _recipient != null
                      ? null
                      : 'Sélectionnez un destinataire.',
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Builder(
                        builder: (context) {
                          final recipient = field.value;
                          final VoidCallback? choose = locked
                              ? null
                              : () async {
                                  final result =
                                      await showDialog<TransactionRecipient>(
                                        context: context,
                                        builder: (_) =>
                                            TransactionRecipientDialog(
                                              api: widget.api,
                                              user: widget.user,
                                              transactionType: _type,
                                            ),
                                      );
                                  if (!mounted ||
                                      !field.mounted ||
                                      result == null)
                                    return;
                                  setState(() => _recipient = result);
                                  field.didChange(result);
                                };
                          if (recipient == null) {
                            return OutlinedButton.icon(
                              icon: const Icon(Icons.search),
                              label: Text(
                                _pending != null
                                    ? 'Destinataire de la demande'
                                    : _deposit || _transfer
                                    ? 'Rechercher un client par numéro'
                                    : 'Saisir le numéro de l’agent',
                              ),
                              onPressed: choose,
                            );
                          }
                          return InputDecorator(
                            decoration: InputDecoration(
                              labelText: _deposit || _transfer
                                  ? 'Client sélectionné'
                                  : 'Agent sélectionné',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                              suffixIcon: IconButton(
                                onPressed: choose,
                                icon: const Icon(Icons.edit_outlined),
                                tooltip: 'Changer de destinataire',
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(recipient.name),
                                if (recipient.phoneNumber case final phone?)
                                  Text(
                                    phone,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                      if (field.errorText case final message?)
                        Text(message, style: errorStyle),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  enabled: !locked,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _transfer
                        ? 'Montant à transférer'
                        : _deposit
                        ? 'Montant à créditer'
                        : 'Montant à retirer',
                    helperText: _deposit || _transfer
                        ? null
                        : 'Montant du retrait hors frais',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) => parseAmount(value ?? '') == null
                      ? 'Saisissez un montant positif valide.'
                      : null,
                ),
                const SizedBox(height: 12),
                _currencyField(
                  _convert ? 'Devise du portefeuille' : 'Devise',
                  _electronic,
                  locked
                      ? null
                      : (value) => setState(() {
                          _electronic = value!;
                          _cash = _convert
                              ? _currencies.firstWhere(
                                  (code) => code != _electronic,
                                )
                              : _electronic;
                        }),
                ),
                if (!_transfer && (_currencies.length > 1 || _convert))
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Espèces dans une autre devise'),
                    value: _convert,
                    onChanged: locked
                        ? null
                        : (enabled) => setState(() {
                            _convert = enabled;
                            _cash = enabled
                                ? _currencies.firstWhere(
                                    (code) => code != _electronic,
                                  )
                                : _electronic;
                          }),
                  ),
                if (!_transfer && _convert) Text('Devise des espèces : $_cash'),
                const SizedBox(height: 12),
                if (_pending == null && _electronic != _cash && hasRate)
                  Text('Taux opérateur : 1 USD = $_rate CDF'),
                if (needsRate && _pending == null)
                  Text(
                    'Aucun taux de change configuré pour cet opérateur.',
                    style: errorStyle,
                  ),
                if (_pending == null && _convert && cash != null)
                  Text(
                    '${_deposit ? 'Espèces à encaisser' : 'Espèces à recevoir'} '
                    '(estimation) : ${money(cash, _cash)}',
                  ),
                if (_pending == null && amount != null && percentage != null)
                  Text(
                    'Frais estimés : ${money(feePreview(amount, percentage), _electronic)}',
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Mot de passe de confirmation',
                  ),
                  validator: (value) => RegExp(r'^\d{6}$').hasMatch(value ?? '')
                      ? null
                      : 'Saisissez les six chiffres du mot de passe.',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: errorStyle),
                ],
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
            onPressed: _busy || (needsRate && _pending == null)
                ? null
                : _submit,
            child: Text(
              _busy
                  ? 'Confirmation…'
                  : _pending == null
                  ? 'Confirmer'
                  : 'Réessayer',
            ),
          ),
        ],
      ),
    );
  }

  Widget _currencyField(
    String label,
    String selected,
    ValueChanged<String?>? changed,
  ) {
    final options = {..._currencies, selected};
    return DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final code in options)
          DropdownMenuItem(value: code, child: Text(code)),
      ],
      onChanged: changed,
    );
  }
}
