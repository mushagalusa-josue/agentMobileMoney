import 'package:intl/intl.dart';

import 'api_client.dart';

const transactionsPath = '/operations/transactions';
const adjustmentsPath = '/operations/money-adjustments';
const moneyCurrencies = ['CDF', 'USD'];
const transactionTypes = {
  'clientDeposit': 'Dépôt client',
  'clientWithdraw': 'Retrait client',
  'clientToClientTransaction': 'Transfert entre clients',
};
const adjustmentTargets = {
  'realActualCash': 'Balance physique de l’opérateur',
  'electronicActualBalance': 'Balance électronique de l’opérateur',
  'agentCashBalance': 'Balance physique de l’agent',
  'agentElectronicBalance': 'Balance électronique de l’agent',
};

final uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
);
final _money = NumberFormat.decimalPatternDigits(
  locale: 'fr',
  decimalDigits: 2,
);

String money(Object? value, Object? currency) =>
    value is num ? '${_money.format(value)} $currency' : 'Non initialisé';

String timestamp(Object? value) {
  final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
  return date == null ? '' : DateFormat('dd/MM/yyyy HH:mm').format(date);
}

String dayLabel(DateTime date) => DateFormat('dd/MM/yyyy').format(date);

List<Json> rows(Object? value) => value is List ? value.cast<Json>() : const [];

String transactionLabel(Object? type) =>
    transactionTypes[type] ?? 'Transaction';

num? parseAmount(String input) {
  final text = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,12}(?:\.\d{1,2})?$').hasMatch(text)) return null;
  final amount = num.tryParse(text);
  return amount != null && amount > 0 ? amount : null;
}

BigInt _scaled(num value, int decimals) =>
    BigInt.parse(value.toStringAsFixed(decimals).replaceAll('.', ''));

num cashPreview(num amount, String electronic, String cash, num? rate) {
  if (electronic == cash) return amount;
  if (rate == null || rate <= 0)
    throw const ApiError(
      'Le taux de change doit être configuré pour cet opérateur.',
    );
  final units = _scaled(rate, 8);
  final scale = BigInt.from(100000000);
  final cents = _scaled(amount, 2);
  final usdToCdf = electronic == 'USD';
  final numerator = cents * (usdToCdf ? units : scale);
  final divisor = usdToCdf ? scale : units;
  return ((numerator + divisor ~/ BigInt.two) ~/ divisor).toDouble() / 100;
}

num feePreview(num amount, num percentage) =>
    ((_scaled(amount, 2) * _scaled(percentage, 4) + BigInt.from(500000)) ~/
            BigInt.from(1000000))
        .toDouble() /
    100;

Map<String, String> dayFilters(DateTime date) => {
  'from': DateTime(date.year, date.month, date.day).toUtc().toIso8601String(),
  'to': DateTime(
    date.year,
    date.month,
    date.day + 1,
  ).subtract(const Duration(milliseconds: 1)).toUtc().toIso8601String(),
};
