import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../data/exchange_rate_settings.dart';
import '../data/ledger.dart';
import '../services/report.dart';
import '../theme/app_colors.dart';
import '../widgets/balance_threshold_form.dart';
import '../widgets/brand.dart';
import '../widgets/exchange_rate_dialog.dart';
import '../widgets/journal_note_dialog.dart';
import '../widgets/operator_badge.dart';
import '../widgets/transaction_form.dart';
import 'cash_and_electronic_page.dart';
import 'correction_history_page.dart';
import 'dashboard_page.dart';
import 'replenishment_page.dart';
import 'report_page.dart';
import 'transactions_page.dart';

const destinations = [
  ('Vue d’ensemble', Icons.grid_view_rounded),
  ('Transactions', Icons.swap_vert_rounded),
  ('Rapport', Icons.bar_chart_rounded),
  ('Caisse', Icons.account_balance_wallet_outlined),
  ('Historique', Icons.history),
];

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({
    super.key,
    required this.ledgers,
    required this.exchangeRates,
    required this.role,
    required this.onLogout,
  });
  final Map<Currency, Ledger> ledgers;
  final ExchangeRateSettings exchangeRates;
  final Role role;
  final VoidCallback onLogout;

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  int section = 0;
  DateTime reportDate = DateTime.now();
  Operator? operatorFilter;
  Operation? operationFilter;
  Currency? currencyFilter;
  final query = TextEditingController();
  bool busy = false;
  Currency currency = Currency.cdf;
  Ledger get ledger => widget.ledgers[currency]!;

  void selectCurrency(Currency next) {
    if (busy || next == currency) return;
    setState(() {
      currency = next;
      query.clear();
    });
  }

  Widget get currencySelector => PopupMenuButton<Currency>(
    tooltip: 'Choisir la devise',
    enabled: !busy,
    initialValue: currency,
    onSelected: selectCurrency,
    itemBuilder: (_) => [
      for (final option in Currency.values)
        PopupMenuItem(value: option, child: Text(option.code)),
    ],
    child: Chip(label: Text(currency.code)),
  );

  List<Transaction> get entries =>
      [...ledger.transactions]..sort((a, b) => b.date.compareTo(a.date));

  List<CurrencyTransaction> get allEntries => [
    for (final source in widget.ledgers.values)
      for (final entry in source.transactions)
        (currency: source.currency, entry: entry),
  ]..sort((a, b) => b.entry.date.compareTo(a.entry.date));

  List<Transaction> onDate(DateTime date) =>
      entries.where((entry) => DateUtils.isSameDay(date, entry.date)).toList();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void notify(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> save(
    Ledger target,
    List<Transaction> updated,
    String message, {
    Correction? correction,
  }) async {
    final error = target.balanceError(updated);
    if (error != null) {
      notify(error);
      return;
    }
    try {
      await target.save(updated, correction: correction);
      if (mounted) notify(message);
    } catch (_) {
      if (mounted) notify('Enregistrement impossible. Réessayez.');
    }
  }

  Future<void> edit({Transaction? existing, Currency? entryCurrency}) async {
    setState(() => busy = true);
    try {
      final result = await showDialog<CurrencyTransaction>(
        context: context,
        builder: (_) => TransactionForm(
          ledgers: widget.ledgers,
          initialCurrency: entryCurrency ?? currency,
          existing: existing,
          exchangeRate: widget.exchangeRates.rate,
        ),
      );
      if (!mounted || result == null) return;
      final changed = result.entry;
      final target = widget.ledgers[result.currency]!;
      Correction? correction;
      if (existing != null) {
        if (changed.reference == existing.reference &&
            changed.operator == existing.operator &&
            changed.operation == existing.operation &&
            changed.amount == existing.amount &&
            changed.conversion == existing.conversion) {
          return;
        }
        correction = await askCorrection(
          existing,
          result.currency,
          after: changed,
        );
        if (!mounted || correction == null) return;
      }
      await save(
        target,
        [
          ...target.transactions.where((entry) => entry.id != changed.id),
          changed,
        ],
        existing == null
            ? 'Transaction enregistrée en ${result.currency.code}.'
            : 'Transaction modifiée.',
        correction: correction,
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> voidTransaction(
    Transaction entry,
    Currency entryCurrency,
  ) async {
    if (widget.role != Role.admin || busy) return;
    setState(() => busy = true);
    try {
      final target = widget.ledgers[entryCurrency]!;
      final correction = await askCorrection(entry, entryCurrency);
      if (!mounted || correction == null) return;
      await save(
        target,
        target.transactions.where((item) => item.id != entry.id).toList(),
        'Transaction annulée.',
        correction: correction,
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<Correction?> askCorrection(
    Transaction before,
    Currency entryCurrency, {
    Transaction? after,
  }) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => JournalNoteDialog(
        currency: entryCurrency,
        title: after == null
            ? 'Annuler la transaction ?'
            : 'Motif de la modification',
        description:
            '${before.reference} · ${entryCurrency.format(before.amount)}',
      ),
    );
    if (!mounted || reason == null) return null;
    return Correction(
      author: widget.role,
      time: DateTime.now(),
      reason: reason,
      before: before,
      after: after,
    );
  }

  Future<void> recordClosing() async {
    final date = reportDate;
    setState(() => busy = true);
    try {
      final closing = await showDialog<CashClosing>(
        context: context,
        builder: (_) => JournalNoteDialog(
          currency: currency,
          title: 'Clôture de caisse',
          description: dateLabel(date),
          expectedCash: ledger.expectedCashFor(date),
          previousClosing: ledger.closingFor(date),
        ),
      );
      if (!mounted || closing == null) return;
      await ledger.saveClosing(date, closing);
      if (mounted) notify('Clôture enregistrée.');
    } catch (_) {
      if (mounted)
        notify('Enregistrement de la clôture impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> exportReport() async {
    setState(() => busy = true);
    final date = reportDate;
    final transactions = onDate(date);
    try {
      final bytes = await dailyReport(
        date,
        transactions,
        currency: currency,
        replenishments: ledger.replenishmentsFor(date),
        expectedCash: ledger.expectedCashFor(date),
        closing: ledger.closingFor(date),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'mobifloat-${currency.code}-${dateLabel(date).replaceAll('/', '-')}.pdf',
      );
    } catch (_) {
      if (mounted) notify('Export PDF impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openReplenishment() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ReplenishmentPage(
            ledgers: widget.ledgers,
            initialCurrency: currency,
          ),
        ),
      );
      if (mounted && saved == true) notify('Réapprovisionnement enregistré.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editExchangeRate() async {
    if (busy || widget.role != Role.admin) return;
    setState(() => busy = true);
    try {
      final rate = await showDialog<ExchangeRate>(
        context: context,
        builder: (_) => ExchangeRateDialog(rate: widget.exchangeRates.rate),
      );
      if (!mounted || rate == null) return;
      await widget.exchangeRates.save(rate);
      if (mounted) notify('Taux de change enregistré. ${rate.label}');
    } catch (_) {
      if (mounted) notify('Enregistrement du taux impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editBalanceAmounts({bool opening = false}) async {
    setState(() => busy = true);
    try {
      final updated = await showDialog<BalanceAmounts>(
        context: context,
        builder: (_) => BalanceThresholdForm(
          currency: currency,
          amounts: opening ? ledger.openingBalances : ledger.thresholds,
          opening: opening,
        ),
      );
      if (!mounted || updated == null) return;
      if (opening) {
        await ledger.saveOpeningBalances(updated);
      } else {
        await ledger.saveThresholds(updated);
      }
      if (mounted) {
        notify(
          opening
              ? 'Soldes de départ enregistrés.'
              : 'Seuils d’alerte enregistrés.',
        );
      }
    } catch (_) {
      if (mounted) notify('Enregistrement impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 950;
      return Scaffold(
        appBar: wide
            ? null
            : AppBar(
                backgroundColor: Colors.white,
                title: const Brand(),
                actions: [
                  currencySelector,
                  IconButton(
                    tooltip: 'Se déconnecter',
                    onPressed: busy ? null : widget.onLogout,
                    icon: const Icon(Icons.logout),
                  ),
                ],
              ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: section,
                onDestinationSelected: (index) =>
                    setState(() => section = index),
                destinations: [
                  for (final item in destinations)
                    NavigationDestination(icon: Icon(item.$2), label: item.$1),
                ],
              ),
        body: Row(
          children: [
            if (wide) sidebar(),
            Expanded(
              child: SafeArea(
                child: SingleChildScrollView(
                  key: ValueKey(section),
                  padding: EdgeInsets.all(wide ? 32 : 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1150),
                      child: switch (section) {
                        0 => DashboardPage(
                          ledger: ledger,
                          ledgers: widget.ledgers,
                          entries: entries,
                          thresholds: ledger.thresholds,
                          role: widget.role,
                          addButton: addButton,
                          onViewTransactions: () => setState(() => section = 1),
                          onSelect: (entry) => showDetails(entry, false),
                        ),
                        1 => TransactionsPage(
                          currencyFilter: currencyFilter,
                          entries: allEntries,
                          query: query,
                          operatorFilter: operatorFilter,
                          operationFilter: operationFilter,
                          addButton: addButton,
                          onSearchChanged: (_) => setState(() {}),
                          onClearSearch: () => setState(query.clear),
                          onOperatorChanged: (value) =>
                              setState(() => operatorFilter = value),
                          onOperationChanged: (value) =>
                              setState(() => operationFilter = value),
                          onCurrencyChanged: (value) =>
                              setState(() => currencyFilter = value),
                          onSelect: (item) => showDetails(
                            item.entry,
                            true,
                            entryCurrency: item.currency,
                          ),
                        ),
                        2 => ReportPage(
                          currency: currency,
                          replenishments: ledger.replenishmentsFor(reportDate),
                          reportDate: reportDate,
                          daily: onDate(reportDate),
                          expectedCash: ledger.expectedCashFor(reportDate),
                          closing: ledger.closingFor(reportDate),
                          onRecordClosing: busy ? null : recordClosing,
                          onPickDate: pickReportDate,
                          onExport: busy ? null : exportReport,
                          onSelect: (entry) => showDetails(entry, false),
                        ),
                        3 => CashAndElectronicPage(
                          ledger: ledger,
                          onReplenish: busy ? null : openReplenishment,
                          canEditExchangeRate: widget.role == Role.admin,
                          onEditExchangeRate: busy ? null : editExchangeRate,
                          ledgers: widget.ledgers,
                          entries: entries,
                          addButton: addButton,
                          onEditThresholds: busy ? null : editBalanceAmounts,
                          onEditOpeningBalances: busy
                              ? null
                              : () => editBalanceAmounts(opening: true),
                          onSelect: (entry) => showDetails(entry, false),
                        ),
                        _ => CorrectionHistoryPage(
                          currency: currency,
                          corrections: ledger.corrections,
                        ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget sidebar() => Container(
    color: navy,
    width: 226,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.all(8), child: Brand(dark: true)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: currencySelector,
            ),
            const SizedBox(height: 36),
            for (final (index, item) in destinations.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  selected: index == section,
                  selectedTileColor: const Color(0xff1d4454),
                  selectedColor: Colors.white,
                  textColor: const Color(0xffccdae6),
                  iconColor: const Color(0xffccdae6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(item.$2, size: 22),
                  title: Text(item.$1),
                  onTap: () => setState(() => section = index),
                ),
              ),
            const Spacer(),
            const Divider(color: Color(0xff375269)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: teal,
                child: Icon(Icons.person_outline, color: Colors.white),
              ),
              title: Text(
                widget.role.label,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
              trailing: IconButton(
                tooltip: 'Se déconnecter',
                onPressed: busy ? null : widget.onLogout,
                icon: const Icon(Icons.logout, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget get addButton => FilledButton.icon(
    onPressed: busy ? null : () => edit(),
    icon: const Icon(Icons.add),
    label: const Text('Nouvelle transaction'),
  );

  Future<void> pickReportDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: reportDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (mounted && date != null) setState(() => reportDate = date);
  }

  Future<void> showDetails(
    Transaction entry,
    bool allowActions, {
    Currency? entryCurrency,
  }) async {
    if (busy) return;
    final denomination = entryCurrency ?? currency;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(entry.reference),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            badge(entry.operator),
            const SizedBox(height: 12),
            Text(
              '${entry.operation.label} · ${denomination.format(entry.amount)}',
            ),
            Text(
              'Commission estimée : ${denomination.format(entry.commission)}',
            ),
            if (entry.conversion case final conversion?)
              Text('Conversion : ${conversionLabel(conversion)}'),
            Text('${dateLabel(entry.date)} à ${timeLabel(entry.date)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
          if (allowActions && !busy && widget.role == Role.admin)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'void'),
              child: const Text('Annuler la transaction'),
            ),
          if (allowActions && !busy)
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'edit'),
              child: const Text('Modifier'),
            ),
        ],
      ),
    );
    if (!mounted || busy) return;
    if (action == 'edit')
      await edit(existing: entry, entryCurrency: denomination);
    if (action == 'void') await voidTransaction(entry, denomination);
  }
}
