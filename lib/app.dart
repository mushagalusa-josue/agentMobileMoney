import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'pages/connected_workspace.dart';
import 'pages/login_page.dart';
import 'pages/server_connection_page.dart';
import 'services/api_client.dart';
import 'theme/app_colors.dart';

class MobiFloat extends StatefulWidget {
  const MobiFloat({super.key, this.api, this.requireServerAddress});
  final ApiClient? api;
  final bool? requireServerAddress;

  @override
  State<MobiFloat> createState() => _MobiFloatState();
}

class _MobiFloatState extends State<MobiFloat> {
  late final _api = widget.api ?? ApiClient();
  late final _manualMode =
      widget.requireServerAddress ??
      (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          !_api.hasConfiguredUrl &&
          const bool.fromEnvironment('LAN_TESTING'));
  late bool _selectingServer = _manualMode;
  ApiUser? _user;
  bool _restoring = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_selectingServer) {
      _restoring = false;
    } else {
      _restore();
    }
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _restore() async {
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      await _api.initialize();
      final user = await _api.restore();
      if (mounted) setState(() => _user = user);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError
              ? error.message
              : 'Impossible de restaurer la session.',
        );
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _signOut() async {
    await _api.signOut();
    if (mounted) setState(() => _user = null);
  }

  Future<void> _connect(String address) async {
    await _api.connectToServer(address);
    if (!mounted) return;
    setState(() => _selectingServer = false);
    await _restore();
  }

  Future<void> _changeServer() async {
    await _api.signOut();
    if (!mounted) return;
    setState(() {
      _user = null;
      _error = null;
      _restoring = false;
      _selectingServer = true;
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MobiFloat',
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        onSurface: navy,
      ),
      scaffoldBackgroundColor: canvas,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(),
      ),
    ),
    home: _selectingServer
        ? ServerConnectionPage(
            loadPreviousAddress: _api.lastServerAddress,
            onConnect: _connect,
          )
        : _restoring
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : _error != null
        ? Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    FilledButton(
                      onPressed: _restore,
                      child: const Text('Réessayer'),
                    ),
                    if (_manualMode)
                      TextButton(
                        onPressed: _changeServer,
                        child: const Text('Modifier l’adresse IP du serveur'),
                      ),
                  ],
                ),
              ),
            ),
          )
        : _user == null
        ? LoginPage(
            api: _api,
            onLogin: (user) => setState(() => _user = user),
            onChangeServer: _manualMode ? _changeServer : null,
          )
        : ConnectedWorkspace(api: _api, user: _user!, onSignOut: _signOut),
  );
}
