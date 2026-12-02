import 'package:shared_preferences/shared_preferences.dart';

import 'ledger.dart';

class ExchangeRateSettings {
  ExchangeRateSettings._(this._preferences, this.rate);

  static const _key = 'mobile_money_usd_rate_hundredths_v1';
  final SharedPreferencesAsync _preferences;
  ExchangeRate? rate;

  static Future<ExchangeRateSettings> load() async {
    final preferences = SharedPreferencesAsync();
    final saved = await preferences.getInt(_key);
    return ExchangeRateSettings._(
      preferences,
      saved != null && saved > 0 ? ExchangeRate(saved) : null,
    );
  }

  Future<void> save(ExchangeRate updated) async {
    await _preferences.setInt(_key, updated.hundredths);
    rate = updated;
  }
}
