import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/exchange_rate_settings.dart';
import 'data/ledger.dart';
import 'pages/login_page.dart';
import 'pages/workspace_page.dart';
import 'theme/app_colors.dart';

class MobiFloat extends StatefulWidget {
  const MobiFloat({
    super.key,
    required this.ledgers,
    required this.exchangeRates,
  });
  final Map<Currency, Ledger> ledgers;
  final ExchangeRateSettings exchangeRates;

  @override
  State<MobiFloat> createState() => _MobiFloatState();
}

class _MobiFloatState extends State<MobiFloat> {
  Role? role;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MobiFloat',
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        onSurface: navy,
      ),
      scaffoldBackgroundColor: canvas,
      fontFamily: 'Roboto',
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: line)),
      ),
    ),
    home: role == null
        ? LoginPage(onLogin: (value) => setState(() => role = value))
        : WorkspacePage(
            ledgers: widget.ledgers,
            exchangeRates: widget.exchangeRates,
            role: role!,
            onLogout: () => setState(() => role = null),
          ),
  );
}
