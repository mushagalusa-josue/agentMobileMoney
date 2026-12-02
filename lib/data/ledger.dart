import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Operator {
  mpesa('M-Pesa', 850000, 8),
  airtel('Airtel Money', 620000, 10),
  orange('Orange Money', 430000, 9);

  const Operator(this.label, this.openingFloat, this.ratePerThousand);
  final String label;
  final int openingFloat;
  final int ratePerThousand;

  int commissionFor(int amount) => (amount * ratePerThousand + 500) ~/ 1000;
}

enum Operation {
  deposit('Dépôt'),
  withdrawal('Retrait');

  const Operation(this.label);
  final String label;
}

enum Role {
  admin('Administrateur', 'admin'),
  agent('Agent', 'agent');

  const Role(this.label, this.login);
  final String label;
  final String login;
}

final _number = NumberFormat.decimalPattern('fr');
final _decimal = NumberFormat.decimalPatternDigits(
  locale: 'fr',
  decimalDigits: 2,
);

enum Currency {
  cdf('CDF'),
  usd('USD');

  const Currency(this.code);
  final String code;
  String get selectionLabel => this == cdf ? 'FC (CDF)' : 'USD';
  Currency get other => this == cdf ? usd : cdf;

  String format(int amount) =>
      '${this == cdf ? _number.format(amount) : _decimal.format(amount / 100)} $code';

  String input(int amount) =>
      this == cdf ? amount.toString() : (amount / 100).toStringAsFixed(2);

  int? parse(String text) {
    final match = RegExp(
      r'^([0-9]{1,12})(?:[.,]([0-9]{1,2}))?$',
    ).firstMatch(text.trim());
    if (match == null) return null;
    final whole = int.parse(match[1]!);
    final fraction = match[2];
    if (this == cdf) return fraction == null ? whole : null;
    return whole * 100 + int.parse((fraction ?? '').padRight(2, '0'));
  }
}

String dateLabel(DateTime date) => DateFormat('dd/MM/yyyy').format(date);
String timeLabel(DateTime date) => DateFormat('HH:mm').format(date);

typedef CurrencyTransaction = ({Currency currency, Transaction entry});
typedef TransactionConversion = ({
  Currency source,
  int amount,
  int rateHundredths,
});

class ExchangeRate {
  const ExchangeRate(this.hundredths);

  final int hundredths;

  static ExchangeRate? parse(String input) {
    final value = Currency.usd.parse(input);
    return value == null || value <= 0 ? null : ExchangeRate(value);
  }

  String get input => Currency.usd.input(hundredths);
  String get label => '1 USD = ${_decimal.format(hundredths / 100)} FC';

  int? convert(int amount, Currency source) {
    final rate = BigInt.from(hundredths);
    final scale = BigInt.from(10000);
    final fromDollars = source == Currency.usd;
    final numerator = BigInt.from(amount) * (fromDollars ? rate : scale);
    final denominator = fromDollars ? scale : rate;
    final rounded = (numerator + denominator ~/ BigInt.two) ~/ denominator;
    final max = BigInt.from(fromDollars ? 999999999999 : 99999999999999);
    return rounded > max ? null : rounded.toInt();
  }
}

String conversionLabel(TransactionConversion conversion) =>
    '${conversion.source.format(conversion.amount)} · ${ExchangeRate(conversion.rateHundredths).label}';

abstract interface class BalanceMovement {
  String get id;
  String get reference;
  DateTime get date;
  Operator? get operator;
  int get cashChange;
  int get floatChange;
}

class Transaction implements BalanceMovement {
  const Transaction({
    required this.id,
    required this.reference,
    required this.operator,
    required this.operation,
    required this.amount,
    required this.date,
    this.conversion,
  });

  final String id;
  final String reference;
  final Operator operator;
  final Operation operation;
  final int amount;
  final DateTime date;
  final TransactionConversion? conversion;

  int get commission => operator.commissionFor(amount);
  int get floatChange => operation == Operation.deposit ? -amount : amount;
  int get cashChange => -floatChange;

  Map<String, Object> toJson() => {
    'id': id,
    'reference': reference,
    'operator': operator.name,
    'operation': operation.name,
    'amount': amount,
    'date': date.toIso8601String(),
    if (conversion case final conversion?)
      'conversion': {
        'source': conversion.source.name,
        'amount': conversion.amount,
        'rateHundredths': conversion.rateHundredths,
      },
  };

  factory Transaction.fromJson(Map<String, dynamic> data) => Transaction(
    id: data['id'] as String,
    reference: data['reference'] as String,
    operator: Operator.values.byName(data['operator'] as String),
    operation: Operation.values.byName(data['operation'] as String),
    amount: data['amount'] as int,
    date: DateTime.parse(data['date'] as String),
    conversion: switch (data['conversion']) {
      {
        'source': final String source,
        'amount': final int amount,
        'rateHundredths': final int rate,
      } =>
        (
          source: Currency.values.byName(source),
          amount: amount,
          rateHundredths: rate,
        ),
      _ => null,
    },
  );
}

enum ReplenishmentType {
  cashContribution('Apport d’espèces'),
  floatPurchase('Achat de float avec la caisse'),
  cashConversion('Conversion de float en espèces'),
  externalFloat('Apport de float financé à l’extérieur');

  const ReplenishmentType(this.label);
  final String label;
  bool get needsOperator => this != cashContribution;
}

class Replenishment implements BalanceMovement {
  const Replenishment({
    required this.id,
    required this.date,
    required this.type,
    required this.amount,
    required this.operator,
    required this.reference,
    required this.provider,
  });

  final String id;
  final DateTime date;
  final ReplenishmentType type;
  final int amount;
  final Operator? operator;
  final String reference;
  final String provider;

  int get cashChange => switch (type) {
    ReplenishmentType.cashContribution ||
    ReplenishmentType.cashConversion => amount,
    ReplenishmentType.floatPurchase => -amount,
    ReplenishmentType.externalFloat => 0,
  };
  int get floatChange => switch (type) {
    ReplenishmentType.floatPurchase ||
    ReplenishmentType.externalFloat => amount,
    ReplenishmentType.cashConversion => -amount,
    ReplenishmentType.cashContribution => 0,
  };

  factory Replenishment.fromJson(Map<String, dynamic> data) => Replenishment(
    id: data['id'] as String,
    date: DateTime.parse(data['date'] as String),
    type: ReplenishmentType.values.byName(data['type'] as String),
    amount: data['amount'] as int,
    operator: data['operator'] == null
        ? null
        : Operator.values.byName(data['operator'] as String),
    reference: data['reference'] as String,
    provider: data['provider'] as String,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'type': type.name,
    'amount': amount,
    'operator': operator?.name,
    'reference': reference,
    'provider': provider,
  };
}

class BalanceAmounts {
  const BalanceAmounts({this.cash = 0, this.operators = const {}});

  final int cash;
  final Map<Operator, int> operators;

  int forOperator(Operator operator) => operators[operator] ?? 0;

  factory BalanceAmounts.fromJson(Map<String, dynamic> data) {
    return BalanceAmounts(
      cash: data['cash'] as int? ?? 0,
      operators: {
        for (final operator in Operator.values)
          operator: data[operator.name] as int? ?? 0,
      },
    );
  }

  Map<String, int> toJson() => {
    'cash': cash,
    for (final operator in Operator.values)
      operator.name: forOperator(operator),
  };
}

class Correction {
  const Correction({
    required this.author,
    required this.time,
    required this.reason,
    required this.before,
    required this.after,
  });

  final Role author;
  final DateTime time;
  final String reason;
  final Transaction before;
  final Transaction? after;

  factory Correction.fromJson(Map<String, dynamic> data) => Correction(
    author: Role.values.byName(data['author'] as String),
    time: DateTime.parse(data['time'] as String),
    reason: data['reason'] as String,
    before: Transaction.fromJson(data['before'] as Map<String, dynamic>),
    after: data['after'] == null
        ? null
        : Transaction.fromJson(data['after'] as Map<String, dynamic>),
  );

  Map<String, Object?> toJson() => {
    'author': author.name,
    'time': time.toIso8601String(),
    'reason': reason,
    'before': before,
    'after': after,
  };
}

class CashClosing {
  const CashClosing({
    required this.expected,
    required this.counted,
    required this.note,
  });

  final int expected;
  final int counted;
  final String note;

  int get difference => counted - expected;

  String discrepancyLabel(String Function(int) format) => switch (difference) {
    < 0 => 'Manquant : ${format(-difference)}',
    > 0 => 'Excédent : ${format(difference)}',
    _ => 'Aucun écart',
  };

  factory CashClosing.fromJson(Map<String, dynamic> data) => CashClosing(
    expected: data['expected'] as int,
    counted: data['counted'] as int,
    note: data['note'] as String,
  );

  Map<String, Object> toJson() => {
    'expected': expected,
    'counted': counted,
    'note': note,
  };
}

class Ledger {
  Ledger._(
    this._preferences,
    this.currency,
    this.transactions,
    this.thresholds,
    this._openingBalances,
    this._corrections,
    this._closings,
    this._replenishments,
  );
  static const _storageKey = 'mobile_money_transactions_v1';
  static const _thresholdsKey = 'mobile_money_balance_thresholds_v1';
  static const _openingBalancesKey = 'mobile_money_opening_balances_v1';
  static const openingCash = 540000;
  final SharedPreferencesAsync _preferences;
  final Currency currency;
  BalanceAmounts _openingBalances;
  BalanceAmounts get openingBalances => _openingBalances;
  bool get canSetOpeningBalances =>
      currency == Currency.usd &&
      transactions.isEmpty &&
      _replenishments.isEmpty &&
      _corrections.isEmpty &&
      _closings.isEmpty;
  int get _openingCash =>
      currency == Currency.cdf ? openingCash : _openingBalances.cash;
  int _openingFloat(Operator operator) => currency == Currency.cdf
      ? operator.openingFloat
      : _openingBalances.forOperator(operator);
  String get _currencySuffix =>
      currency == Currency.cdf ? '' : '_${currency.name}';
  List<Transaction> transactions;
  BalanceAmounts thresholds;
  List<Correction> _corrections;
  Map<String, CashClosing> _closings;
  List<Replenishment> _replenishments;

  List<Replenishment> replenishmentsFor(DateTime date) {
    final day = dateLabel(date);
    return _replenishments
        .where((movement) => dateLabel(movement.date) == day)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<Correction> get corrections => List.unmodifiable(_corrections.reversed);

  CashClosing? closingFor(DateTime date) => _closings[dateLabel(date)];

  int expectedCashFor(DateTime date) {
    final nextDay = DateTime(date.year, date.month, date.day + 1);
    return _cashFor([
      ...transactions.where((entry) => entry.date.isBefore(nextDay)),
      ..._replenishments.where((entry) => entry.date.isBefore(nextDay)),
    ]);
  }

  static Future<Ledger> load([Currency currency = Currency.cdf]) async {
    final preferences = SharedPreferencesAsync();
    final suffix = currency == Currency.cdf ? '' : '_${currency.name}';
    final raw = await preferences.getString('$_storageKey$suffix');
    final decoded = raw == null ? null : jsonDecode(raw);
    final state = decoded is Map<String, dynamic> ? decoded : null;
    final entries = decoded == null
        ? (currency == Currency.cdf ? _sample() : <Transaction>[])
        : ((state?['transactions'] ?? decoded) as List)
              .map(
                (value) => Transaction.fromJson(value as Map<String, dynamic>),
              )
              .toList();
    final rawThresholds = await preferences.getString('$_thresholdsKey$suffix');
    final rawOpeningBalances = await preferences.getString(
      '$_openingBalancesKey$suffix',
    );
    final thresholds = rawThresholds == null
        ? const BalanceAmounts()
        : BalanceAmounts.fromJson(
            jsonDecode(rawThresholds) as Map<String, dynamic>,
          );
    return Ledger._(
      preferences,
      currency,
      entries,
      thresholds,
      rawOpeningBalances == null
          ? const BalanceAmounts()
          : BalanceAmounts.fromJson(
              jsonDecode(rawOpeningBalances) as Map<String, dynamic>,
            ),
      [
        for (final value in (state?['corrections'] as List? ?? []))
          Correction.fromJson(value as Map<String, dynamic>),
      ],
      {
        for (final entry
            in (state?['closings'] as Map<String, dynamic>? ?? {}).entries)
          entry.key: CashClosing.fromJson(entry.value as Map<String, dynamic>),
      },
      [
        for (final value in (state?['replenishments'] as List? ?? []))
          Replenishment.fromJson(value as Map<String, dynamic>),
      ],
    );
  }

  Future<void> saveThresholds(BalanceAmounts updated) async {
    await _preferences.setString(
      '$_thresholdsKey$_currencySuffix',
      jsonEncode(updated),
    );
    thresholds = updated;
  }

  Future<void> saveOpeningBalances(BalanceAmounts updated) async {
    if (!canSetOpeningBalances) throw StateError('Opening balances are locked');
    await _preferences.setString(
      '$_openingBalancesKey$_currencySuffix',
      jsonEncode(updated),
    );
    _openingBalances = updated;
  }

  Future<void> save(List<Transaction> entries, {Correction? correction}) async {
    final corrections = [..._corrections, if (correction != null) correction];
    await _saveState(entries, corrections, _closings, _replenishments);
    transactions = entries;
    _corrections = corrections;
  }

  Future<void> saveClosing(DateTime date, CashClosing closing) async {
    final closings = {..._closings, dateLabel(date): closing};
    await _saveState(transactions, _corrections, closings, _replenishments);
    _closings = closings;
  }

  Future<String?> saveReplenishment(Replenishment movement) async {
    if (movement.amount <= 0 ||
        movement.type.needsOperator != (movement.operator != null)) {
      return 'Vérifiez le montant et le solde à réapprovisionner.';
    }
    final updated = [..._replenishments, movement];
    final error = _balanceError([...transactions, ...updated]);
    if (error != null) return error;
    await _saveState(transactions, _corrections, _closings, updated);
    _replenishments = updated;
    return null;
  }

  Future<void> _saveState(
    List<Transaction> entries,
    List<Correction> corrections,
    Map<String, CashClosing> closings,
    List<Replenishment> replenishments,
  ) => _preferences.setString(
    '$_storageKey$_currencySuffix',
    jsonEncode({
      'transactions': entries,
      'corrections': corrections,
      'closings': closings,
      'replenishments': replenishments,
    }),
  );

  int floatFor(Operator operator, Iterable<Transaction> entries) =>
      <BalanceMovement>[...entries, ..._replenishments]
          .where((entry) => entry.operator == operator)
          .fold(
            _openingFloat(operator),
            (total, entry) => total + entry.floatChange,
          );

  int cashFor(Iterable<Transaction> entries) =>
      _cashFor([...entries, ..._replenishments]);

  int _cashFor(Iterable<BalanceMovement> entries) =>
      entries.fold(_openingCash, (total, entry) => total + entry.cashChange);

  String? balanceError(List<Transaction> entries) =>
      _balanceError([...entries, ..._replenishments]);

  String? _balanceError(List<BalanceMovement> entries) {
    final ordered = [...entries]
      ..sort((a, b) {
        final comparison = a.date.compareTo(b.date);
        return comparison == 0 ? a.id.compareTo(b.id) : comparison;
      });
    final floats = {
      for (final operator in Operator.values) operator: _openingFloat(operator),
    };
    var cash = _openingCash;
    for (final entry in ordered) {
      final operator = entry.operator;
      final reference = entry is Replenishment && entry.reference.isEmpty
          ? entry.type.label
          : entry.reference;
      cash += entry.cashChange;
      if (operator != null) {
        final balance = floats[operator]! + entry.floatChange;
        if (balance < 0) {
          return 'Montant ${operator.label} insuffisant à l’opération $reference. Il manque ${currency.format(-balance)}.';
        }
        floats[operator] = balance;
      }
      if (cash < 0) {
        return 'Caisse insuffisante à l’opération $reference. Il manque ${currency.format(-cash)}.';
      }
    }
    return null;
  }

  static List<Transaction> _sample() {
    final now = DateTime.now();
    final samples = [
      (Operator.mpesa, Operation.deposit, 75000),
      (Operator.airtel, Operation.withdrawal, 42000),
      (Operator.orange, Operation.deposit, 38000),
      (Operator.mpesa, Operation.withdrawal, 65000),
      (Operator.airtel, Operation.deposit, 90000),
      (Operator.orange, Operation.withdrawal, 28000),
    ];
    return [
      for (var i = 0; i < samples.length; i++)
        Transaction(
          id: 'demo-$i',
          reference: 'MM-${1041 + i}',
          operator: samples[i].$1,
          operation: samples[i].$2,
          amount: samples[i].$3,
          date: DateTime(now.year, now.month, now.day, 0, i + 1).isAfter(now)
              ? now
              : DateTime(now.year, now.month, now.day, 0, i + 1),
        ),
    ];
  }
}

class Totals {
  Totals(this.entries);
  final List<Transaction> entries;
  int volume(Operation operation) => entries
      .where((entry) => entry.operation == operation)
      .fold(0, (sum, entry) => sum + entry.amount);
  int get commissions =>
      entries.fold(0, (sum, entry) => sum + entry.commission);
}
