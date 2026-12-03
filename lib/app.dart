import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'pages/connected_workspace.dart';
import 'pages/login_page.dart';
import 'services/api_client.dart';
import 'theme/app_colors.dart';

class MobiFloat extends StatefulWidget {
  const MobiFloat({super.key});

  @override
  State<MobiFloat> createState() => _MobiFloatState();
}

class _MobiFloatState extends State<MobiFloat> {
  final _api = ApiClient();
  ApiUser? _user;
  bool _restoring = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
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
    home: _restoring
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
                  ],
                ),
              ),
            ),
          )
        : _user == null
        ? LoginPage(api: _api, onLogin: (user) => setState(() => _user = user))
        : ConnectedWorkspace(api: _api, user: _user!, onSignOut: _signOut),
  );
}
