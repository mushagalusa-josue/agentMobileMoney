import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/server_money.dart';
import '../services/transaction_recipients.dart';

class TransactionRecipientDialog extends StatefulWidget {
  const TransactionRecipientDialog({
    super.key,
    required this.api,
    required this.user,
    required this.transactionType,
  });
  final ApiClient api;
  final ApiUser user;
  final String transactionType;
  @override
  State<TransactionRecipientDialog> createState() =>
      _TransactionRecipientDialogState();
}

class _TransactionRecipientDialogState
    extends State<TransactionRecipientDialog> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  late final _prefix = TextEditingController(
    text: widget.user.countryNumberPrefix,
  );
  Json? _found;
  bool _busy = false;
  String? _error;
  bool get _agent => widget.transactionType == 'clientWithdraw';
  @override
  void dispose() {
    _phone.dispose();
    _prefix.dispose();
    super.dispose();
  }

  void _clear(String _) => setState(() {
    _found = null;
    _error = null;
  });
  Future<void> _lookup() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _found = null;
      _error = null;
    });
    try {
      final result = await widget.api.request(
        'POST',
        '$transactionsPath/recipient-lookup',
        body: {
          'phoneNumber': _phone.text.trim(),
          'countryNumberPrefix': _prefix.text.trim(),
          'transactionType': widget.transactionType,
        },
      );
      if (result is! Json ||
          result['id'] is! String ||
          !uuidPattern.hasMatch(result['id'] as String) ||
          result['name'] is! String ||
          result['id'] == widget.user.id)
        throw const ApiError('Destinataire introuvable. Vérifiez le numéro.');
      if (mounted) setState(() => _found = result);
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Recherche impossible. Réessayez.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_agent ? 'Numéro de l’agent' : 'Numéro du client'),
    scrollable: true,
    content: SizedBox(
      width: 400,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Saisissez le numéro complet d’un destinataire du même opérateur.',
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 90,
                  child: TextFormField(
                    controller: _prefix,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Indicatif'),
                    onChanged: _clear,
                    validator: (value) =>
                        RegExp(
                          r'^\+[1-9][0-9]{0,2}$',
                        ).hasMatch(value?.trim() ?? '')
                        ? null
                        : 'Ex. : +243',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _phone,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: _agent
                          ? 'Numéro de l’agent'
                          : 'Numéro du client',
                    ),
                    onChanged: _clear,
                    onFieldSubmitted: (_) => _lookup(),
                    validator: (value) {
                      var number = (value ?? '').trim().replaceAll(
                        RegExp(r'[ ()-]'),
                        '',
                      );
                      if (number.startsWith(_prefix.text.trim())) {
                        number = number.substring(_prefix.text.trim().length);
                      } else if (number.startsWith('0') &&
                          number.length == 10) {
                        number = number.substring(1);
                      }
                      return RegExp(r'^[0-9]{9}$').hasMatch(number)
                          ? null
                          : 'Saisissez les 9 chiffres du numéro.';
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _lookup,
              icon: const Icon(Icons.search),
              label: const Text('Rechercher'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_found case final person?)
              Card(
                child: ListTile(
                  title: Text(person['name'] as String),
                  subtitle: Text(
                    '${person['countryNumberPrefix']} ${person['phoneNumber']}',
                  ),
                  trailing: const Icon(Icons.check_circle_outline),
                  onTap: () => Navigator.pop<TransactionRecipient>(context, (
                    id: person['id'] as String,
                    name: person['name'] as String,
                    phoneNumber: recipientPhone(person),
                  )),
                ),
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
    ],
  );
}
