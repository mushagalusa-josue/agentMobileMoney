import 'package:flutter/material.dart';

import 'app.dart';
import 'data/exchange_rate_settings.dart';
import 'data/ledger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final ledgers = await Future.wait(Currency.values.map(Ledger.load));
    runApp(
      MobiFloat(
        exchangeRates: await ExchangeRateSettings.load(),
        ledgers: {for (final ledger in ledgers) ledger.currency: ledger},
      ),
    );
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Impossible de charger les données locales. Relancez l’application.',
            ),
          ),
        ),
      ),
    );
  }
}
