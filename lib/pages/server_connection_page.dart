import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/local_network.dart';
import '../widgets/brand.dart';
import '../widgets/panel.dart';

class ServerConnectionPage extends StatefulWidget {
  const ServerConnectionPage({
    super.key,
    required this.loadPreviousAddress,
    required this.onConnect,
  });
  final Future<String?> Function() loadPreviousAddress;
  final Future<void> Function(String address) onConnect;

  @override
  State<ServerConnectionPage> createState() => _ServerConnectionPageState();
}

class _ServerConnectionPageState extends State<ServerConnectionPage> {
  final _form = GlobalKey<FormState>();
  final _ip = TextEditingController();
  final _port = TextEditingController(text: '3000');
  bool _edited = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPrevious();
  }

  Future<void> _loadPrevious() async {
    try {
      final saved = await widget.loadPreviousAddress();
      final uri = saved == null ? null : Uri.tryParse(saved);
      if (mounted && !_edited && uri != null && _validIp(uri.host)) {
        _ip.text = uri.host;
        _port.text = '${uri.port}';
      }
    } catch (_) {
      // A remembered address is optional; the user can always enter it again.
    }
  }

  bool _validIp(String value) =>
      RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(value) &&
      isLocalNetworkHost(value);

  Future<void> _connect() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final address = Uri(
        scheme: 'http',
        host: _ip.text.trim(),
        port: int.parse(_port.text.trim()),
        path: '/api',
      );
      await widget.onConnect(address.toString());
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Connexion impossible. Vérifiez l’adresse IP, le Wi-Fi et le serveur, puis réessayez.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _ip.dispose();
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Panel(
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Brand(),
                    const SizedBox(height: 24),
                    Text(
                      'Connexion au serveur',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Connectez le téléphone au même réseau Wi-Fi que le PC, puis saisissez l’adresse IPv4 affichée par ipconfig sur le PC.',
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _ip,
                      enabled: !_busy,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Adresse IP du PC',
                        hintText: '192.168.1.75',
                      ),
                      onChanged: (_) => _edited = true,
                      validator: (value) => _validIp(value?.trim() ?? '')
                          ? null
                          : 'Saisissez l’adresse IPv4 locale du PC.',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _port,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.go,
                      decoration: const InputDecoration(
                        labelText: 'Port',
                        helperText:
                            '3000 par défaut · 8000 si votre serveur utilise ce port',
                      ),
                      onChanged: (_) => _edited = true,
                      onFieldSubmitted: (_) => _connect(),
                      validator: (value) {
                        final port = int.tryParse(value?.trim() ?? '');
                        return port != null && port >= 1 && port <= 65535
                            ? null
                            : 'Saisissez un port entre 1 et 65535.';
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Émulateur Android : utilisez 10.0.2.2.',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 20),
                    if (_busy) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                    ],
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton.icon(
                      onPressed: _busy ? null : _connect,
                      icon: const Icon(Icons.lan_outlined),
                      label: Text(
                        _busy ? 'Vérification…' : 'Vérifier et continuer',
                      ),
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
