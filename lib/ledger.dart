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
String cdf(int amount) => '${_number.format(amount)} CDF';
String dateLabel(DateTime date) => DateFormat('dd/MM/yyyy').format(date);
String timeLabel(DateTime date) => DateFormat('HH:mm').format(date);

class Transaction {
  const Transaction({
    required this.id,
    required this.reference,
    required this.operator,
    required this.operation,
    required this.amount,
    required this.date,
  });

  final String id;
  final String reference;
  final Operator operator;
  final Operation operation;
  final int amount;
  final DateTime date;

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
  };

  factory Transaction.fromJson(Map<String, dynamic> data) => Transaction(
    id: data['id'] as String,
    reference: data['reference'] as String,
    operator: Operator.values.byName(data['operator'] as String),
    operation: Operation.values.byName(data['operation'] as String),
    amount: data['amount'] as int,
    date: DateTime.parse(data['date'] as String),
  );
}

class Ledger {
  Ledger._(this._preferences, this.transactions);
  static const _storageKey = 'mobile_money_transactions_v1';
  static const openingCash = 540000;
  final SharedPreferencesAsync _preferences;
  List<Transaction> transactions;

  static Future<Ledger> load() async {
    final preferences = SharedPreferencesAsync();
    final raw = await preferences.getString(_storageKey);
    final entries = raw == null
        ? _sample()
        : (jsonDecode(raw) as List)
              .map(
                (value) => Transaction.fromJson(value as Map<String, dynamic>),
              )
              .toList();
    return Ledger._(preferences, entries);
  }

  Future<void> save(List<Transaction> entries) async {
    await _preferences.setString(_storageKey, jsonEncode(entries));
    transactions = entries;
  }

  static int floatFor(Operator operator, Iterable<Transaction> entries) =>
      entries
          .where((entry) => entry.operator == operator)
          .fold(
            operator.openingFloat,
            (total, entry) => total + entry.floatChange,
          );

  static int cashFor(Iterable<Transaction> entries) =>
      entries.fold(openingCash, (total, entry) => total + entry.cashChange);

  static String? balanceError(List<Transaction> entries) {
    final ordered = [...entries]
      ..sort((a, b) {
        final comparison = a.date.compareTo(b.date);
        return comparison == 0 ? a.id.compareTo(b.id) : comparison;
      });
    final floats = {
      for (final operator in Operator.values) operator: operator.openingFloat,
    };
    var cash = openingCash;
    for (final entry in ordered) {
      final balance = floats[entry.operator]! + entry.floatChange;
      cash += entry.cashChange;
      if (balance < 0) {
        return 'Float ${entry.operator.label} insuffisant à l’opération ${entry.reference}.';
      }
      if (cash < 0)
        return 'Caisse insuffisante à l’opération ${entry.reference}.';
      floats[entry.operator] = balance;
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
