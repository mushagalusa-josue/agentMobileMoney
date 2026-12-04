import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/server_money.dart';
import '../services/transaction_recipients.dart';
import '../widgets/connected_adjustment_form.dart';
import '../widgets/connected_transaction_form.dart';
import '../widgets/account_editor_dialog.dart';
import '../widgets/operator_settings_dialog.dart';
import '../widgets/operations_history_tabs.dart';
import '../widgets/transaction_receipt_dialog.dart';
import '../widgets/workspace_scaffold.dart';
import 'connected_dashboard_page.dart';
import 'connected_clients_page.dart';
import 'connected_report_page.dart';
import 'connected_settings_page.dart';
import 'managed_accounts_page.dart';
import 'connected_history_page.dart';

class ConnectedWorkspace extends StatefulWidget {
  const ConnectedWorkspace({
    super.key,
    required this.api,
    required this.user,
    required this.onSignOut,
  });

  final ApiClient api;
  final ApiUser user;
  final Future<void> Function() onSignOut;

  @override
  State<ConnectedWorkspace> createState() => _ConnectedWorkspaceState();
}

class _ConnectedWorkspaceState extends State<ConnectedWorkspace> {
  Json? _dashboard;
  Json? _settings;
  int _tab = 0;
  bool _clientsOpened = false;
  bool _agentsOpened = false;
  final _createdClients = <TransactionRecipient>[];
  int _revision = 0;
  bool _busy = false;
  bool _loading = true;
  String? _dashboardError;

  ApiClient get _api => widget.api;
  ApiUser get _user => widget.user;
  bool get _canTransact => _user.role == 'agent' || _user.role == 'user';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _notice(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _verifySession() async {
    try {
      await _api.me();
      return true;
    } on ApiError catch (error) {
      if (error.status == 401) {
        await widget.onSignOut();
        return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _handleError(ApiError error) async {
    if (error.status == 401) await _verifySession();
  }

  Future<void> _refresh({bool history = false}) async {
    setState(() {
      _loading = true;
      _dashboardError = null;
      if (history) _revision++;
    });
    try {
      final dashboard = await _api.dashboard(_user);
      if (!mounted) return;
      setState(() => _dashboard = dashboard);
      if (_user.operatorId case final id?) {
        final settings = await _api.settings(id);
        if (mounted) setState(() => _settings = settings);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ApiError) await _handleError(error);
      if (mounted)
        setState(
          () => _dashboardError = _message(
            error,
            'Impossible de charger le tableau de bord.',
          ),
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(Object error, String fallback) =>
      error is ApiError ? error.message : fallback;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (error is ApiError && error.status == 401 && !await _verifySession())
        return;
      _notice(_message(error, 'Action impossible. Réessayez.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openTransaction([
    TransactionRecipient? recipient,
    String? type,
  ]) => _run(() async {
    final operatorId = _user.operatorId;
    if (!_canTransact || operatorId == null)
      throw const ApiError('Aucun opérateur associé à ce compte.');
    final pending = await _api.pending(_user);
    Json settings = _settings ?? {};
    try {
      settings = await _api.settings(operatorId);
    } catch (_) {
      if (pending == null) rethrow;
    }
    if (pending == null && !_hasAllowedCurrency(settings))
      throw const ApiError('Aucune devise autorisée pour cet opérateur.');
    if (!mounted) return;
    final receipt = await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConnectedTransactionForm(
        api: _api,
        user: _user,
        settings: settings,
        pending: pending,
        verifySession: _verifySession,
        initialRecipient: recipient,
        initialType: type,
      ),
    );
    if (!mounted || receipt == null) return;
    final refresh = _refresh(history: true);
    await _showReceipt(receipt);
    await refresh;
  });

  bool _hasAllowedCurrency(Json settings) =>
      (settings['allowedCurrencies'] as List? ?? []).any(
        moneyCurrencies.contains,
      );

  Future<void> _createClient() => _run(() async {
    final operatorId = _user.operatorId;
    if (_user.role != 'agent' || operatorId == null) return;
    final client = await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          AccountEditorDialog(api: _api, role: 'user', operatorId: operatorId),
    );
    if (!mounted || client == null) return;
    setState(
      () => _createdClients.add((
        id: client['id'] as String,
        name: client['name'] as String,
        phoneNumber: recipientPhone(client),
      )),
    );
    final refresh = _refresh(history: true);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Client créé'),
        content: SelectableText(
          '${client['name']}\nIdentifiant : ${client['id']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
    await refresh;
  });

  Future<void> _receipt(String id) => _run(() async {
    final receipt = await _api.receipt(id);
    if (mounted) await _showReceipt(receipt);
  });

  Future<void> _showReceipt(Json receipt) => showDialog<void>(
    context: context,
    builder: (_) => TransactionReceiptDialog(receipt: receipt),
  );

  Future<void> _adjust([String? operator]) => _run(() async {
    if (_user.role != 'superAdmin') operator = _user.operatorId;
    final agents = operator == null
        ? <Json>[]
        : await _api.allPages('/agents', {'operatorId': operator!});
    if (!mounted) return;
    final receipt = await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConnectedAdjustmentForm(
        api: _api,
        operator: operator,
        operators: _user.role == 'superAdmin'
            ? rows(_dashboard?['operators'])
            : const [],
        agents: agents,
      ),
    );
    if (receipt == null || !mounted) return;
    _notice(
      'Réapprovisionnement enregistré. Nouveau solde : ${money(receipt['amountAfterAdjustment'], receipt['currency'])}.',
    );
    await _refresh(history: true);
  });

  Future<void> _saveOwnSettings(Json changes) async {
    final operator = _user.operatorId;
    if (_user.role != 'admin' || operator == null)
      throw const ApiError('Aucun opérateur associé à ce compte.');
    await _api.updateSettings(operator, changes);
    if (!mounted) return;
    _notice('Réglages de l’opérateur enregistrés.');
    await _refresh();
  }

  Future<void> _editSettings(String operator) => _run(() async {
    if (!_user.manages) return;
    final settings = await _api.settings(operator);
    if (!mounted) return;
    final changes = await showDialog<Json>(
      context: context,
      builder: (_) => OperatorSettingsDialog(settings: settings),
    );
    if (changes == null || changes.isEmpty || !mounted) return;
    await _api.updateSettings(operator, changes);
    _notice('Réglages de l’opérateur enregistrés.');
    await _refresh();
  });

  @override
  Widget build(BuildContext context) => WorkspaceScaffold(
    index: _tab,
    onSelect: (index) => setState(() {
      _tab = index;
      if (_user.role == 'agent' && index == 3) _clientsOpened = true;
      if (_user.manages && index == 3) _agentsOpened = true;
    }),
    busy: _busy,
    showSettings: _user.manages,
    showReports: _user.role != 'user',
    showClients: _user.role == 'agent',
    showAgents: _user.manages,
    transactionLabel: _user.role == 'user' ? 'Demander un retrait' : null,
    onTransaction: _openTransaction,
    onSignOut: () => _run(widget.onSignOut),
    children: [
      ConnectedDashboardPage(
        user: _user,
        dashboard: _dashboard,
        busy: _busy,
        loading: _loading,
        error: _dashboardError,
        onRefresh: () => _refresh(history: true),
        onTransaction: _openTransaction,
        onTransfer: () => _openTransaction(null, 'clientToClientTransaction'),
        onCreateClient: _createClient,
        onAdjust: _adjust,
        onReceipt: _receipt,
      ),
      if (_user.manages)
        OperationsHistoryTabs(
          transactions: _history(),
          adjustments: _history(adjustments: true),
        )
      else
        _history(),
      if (_user.role != 'user')
        ConnectedReportPage(
          api: _api,
          includeAdjustments: _user.manages,
          user: _user,
          operators: rows(_dashboard?['operators']),
          busy: _busy,
          run: _run,
        ),
      if (_user.role == 'agent')
        if (_clientsOpened)
          ConnectedClientsPage(
            api: _api,
            user: _user,
            created: _createdClients,
            revision: _revision,
            onCreate: _busy ? null : _createClient,
            onDeposit: _busy ? null : _openTransaction,
          )
        else
          const SizedBox.shrink(),
      if (_user.manages)
        if (_agentsOpened)
          ManagedAccountsPage(
            api: _api,
            user: _user,
            operators: rows(_dashboard?['operators']),
            onChanged: () => _refresh(history: true),
          )
        else
          const SizedBox.shrink(),
      if (_user.manages)
        ConnectedSettingsPage(
          direct: _user.role == 'admin',
          settings: _settings,
          onSave: _user.role == 'admin' ? _saveOwnSettings : null,
          operators: rows(_dashboard?['operators']),
          loading: _loading,
          error: _dashboardError,
          onRefresh: _busy || _loading ? null : _refresh,
          onEdit: _busy ? null : _editSettings,
        ),
    ],
  );

  Widget _history({bool adjustments = false}) => ConnectedHistoryPage(
    api: _api,
    user: _user,
    operators: rows(_dashboard?['operators']),
    revision: _revision,
    onReceipt: _receipt,
    onError: _handleError,
    adjustments: adjustments,
    onAdjust: _user.manages && !_busy ? () => _adjust() : null,
  );
}
