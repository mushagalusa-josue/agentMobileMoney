import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/brand.dart';
import '../widgets/panel.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.api,
    required this.onLogin,
    this.onChangeServer,
  });

  final ApiClient api;
  final ValueChanged<ApiUser> onLogin;
  final VoidCallback? onChangeServer;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _prefix = TextEditingController(text: '+243');
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _prefix.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await widget.api.login(
        _phone.text,
        _password.text,
        _prefix.text,
      );
      if (mounted) widget.onLogin(user);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Connexion impossible.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Panel(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Brand()),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 90,
                          child: TextFormField(
                            controller: _prefix,
                            enabled: !_busy,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Indicatif',
                            ),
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
                            decoration: const InputDecoration(
                              labelText: 'Numéro de téléphone',
                            ),
                            validator: (value) {
                              final phone = value?.trim() ?? '';
                              final prefix = _prefix.text.trim();
                              final national = phone.startsWith(prefix)
                                  ? phone.substring(prefix.length)
                                  : phone;
                              final valid = phone.startsWith('+')
                                  ? RegExp(r'^\d{9}$').hasMatch(national)
                                  : RegExp(r'^0?\d{9}$').hasMatch(national);
                              return valid
                                  ? null
                                  : 'Saisissez un numéro de téléphone valide.';
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: _hidden,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidden = !_hidden),
                          icon: Icon(
                            _hidden ? Icons.visibility : Icons.visibility_off,
                          ),
                        ),
                      ),
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) =>
                          RegExp(r'^\d{6}$').hasMatch(value ?? '')
                          ? null
                          : 'Saisissez les six chiffres de votre mot de passe.',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? 'Connexion…' : 'Se connecter'),
                    ),
                    if (widget.onChangeServer != null)
                      TextButton(
                        onPressed: _busy ? null : widget.onChangeServer,
                        child: const Text('Modifier l’adresse IP du serveur'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
