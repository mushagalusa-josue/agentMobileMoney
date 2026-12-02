import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:printing/printing.dart';

import 'ledger.dart';
import 'report.dart';
import 'transaction_form.dart';

const navy = Color(0xff10253b);
const teal = Color(0xff087c70);
const muted = Color(0xff516579);
const canvas = Color(0xffeff4f8);
const line = Color(0xffe0e9f0);
const operatorsTheme = {
  Operator.mpesa: (Color(0xffe3f4eb), Color(0xff126746)),
  Operator.airtel: (Color(0xffffe9ed), Color(0xffa02945)),
  Operator.orange: (Color(0xffffefdf), Color(0xff8b4908)),
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(MobiFloat(ledger: await Ledger.load()));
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

class MobiFloat extends StatefulWidget {
  const MobiFloat({super.key, required this.ledger});
  final Ledger ledger;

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
        ? Login(onLogin: (value) => setState(() => role = value))
        : Workspace(
            ledger: widget.ledger,
            role: role!,
            onLogout: () => setState(() => role = null),
          ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.dark = false});
  final bool dark;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: teal,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.account_balance_wallet_outlined,
          color: Colors.white,
          size: 22,
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'MobiFloat',
            style: TextStyle(
              color: dark ? Colors.white : navy,
              fontWeight: FontWeight.w800,
              fontSize: 22,
            ),
          ),
        ),
      ),
    ],
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

class Login extends StatefulWidget {
  const Login({super.key, required this.onLogin});
  final ValueChanged<Role> onLogin;

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final login = TextEditingController();
  final password = TextEditingController();
  bool hidden = true;
  String? error;

  @override
  void dispose() {
    login.dispose();
    password.dispose();
    super.dispose();
  }

  void submit() {
    for (final role in Role.values) {
      if (login.text.trim().toLowerCase() == role.login &&
          password.text == 'demo123') {
        widget.onLogin(role);
        return;
      }
    }
    setState(() => error = 'Identifiant ou mot de passe incorrect.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Panel(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Brand(),
                  const SizedBox(height: 28),
                  Text(
                    'Connexion',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Gestion du point de vente mobile money',
                    style: TextStyle(color: muted),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: login,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Identifiant',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: hidden,
                    onSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: hidden
                            ? 'Afficher le mot de passe'
                            : 'Masquer le mot de passe',
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => hidden = !hidden),
                      ),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: submit,
                      child: const Text('Se connecter'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'Comptes de démonstration',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text('Administrateur : admin · Agent : agent'),
                  const Text('Mot de passe : demo123'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const destinations = [
  ('Vue d’ensemble', Icons.grid_view_rounded),
  ('Transactions', Icons.swap_vert_rounded),
  ('Rapport', Icons.bar_chart_rounded),
];

class Workspace extends StatefulWidget {
  const Workspace({
    super.key,
    required this.ledger,
    required this.role,
    required this.onLogout,
  });
  final Ledger ledger;
  final Role role;
  final VoidCallback onLogout;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  int section = 0;
  DateTime reportDate = DateTime.now();
  Operator? operatorFilter;
  Operation? operationFilter;
  final query = TextEditingController();
  bool busy = false;

  List<Transaction> get entries =>
      [...widget.ledger.transactions]..sort((a, b) => b.date.compareTo(a.date));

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

  Future<void> save(List<Transaction> updated, String message) async {
    final error = Ledger.balanceError(updated);
    if (error != null) {
      notify(error);
      return;
    }
    try {
      await widget.ledger.save(updated);
      if (mounted) notify(message);
    } catch (_) {
      if (mounted) notify('Enregistrement impossible. Réessayez.');
    }
  }

  Future<void> edit([Transaction? existing]) async {
    setState(() => busy = true);
    try {
      final changed = await showDialog<Transaction>(
        context: context,
        builder: (_) => TransactionForm(existing: existing, entries: entries),
      );
      if (!mounted || changed == null) return;
      await save(
        [...entries.where((entry) => entry.id != changed.id), changed],
        existing == null ? 'Transaction enregistrée.' : 'Transaction modifiée.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(Transaction entry) async {
    if (widget.role != Role.admin || busy) return;
    setState(() => busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Supprimer la transaction ?'),
          content: Text(
            '${entry.reference} · ${cdf(entry.amount)}. Les soldes seront recalculés.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Supprimer'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await save(
        entries.where((item) => item.id != entry.id).toList(),
        'Transaction supprimée.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> exportReport() async {
    setState(() => busy = true);
    final date = reportDate;
    final transactions = onDate(date);
    try {
      final bytes = await dailyReport(date, transactions);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'mobifloat-${dateLabel(date).replaceAll('/', '-')}.pdf',
      );
    } catch (_) {
      if (mounted) notify('Export PDF impossible. Réessayez.');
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
                        0 => dashboard(),
                        1 => transactions(),
                        _ => report(),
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

  Widget heading(String title, String subtitle, Widget action) => Wrap(
    spacing: 24,
    runSpacing: 14,
    crossAxisAlignment: WrapCrossAlignment.center,
    alignment: WrapAlignment.spaceBetween,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: muted)),
        ],
      ),
      action,
    ],
  );

  Widget get addButton => FilledButton.icon(
    onPressed: busy ? null : () => edit(),
    icon: const Icon(Icons.add),
    label: const Text('Nouvelle transaction'),
  );

  Widget dashboard() {
    final now = DateTime.now();
    final today = onDate(now);
    final all = entries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Tableau de bord',
          '${dateLabel(now)} · ${widget.role.label}',
          addButton,
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [navy, Color(0xff115b62)]),
          ),
          child: metricGrid([
            summary(
              'Float électronique total',
              cdf(
                Operator.values.fold(
                  0,
                  (sum, op) => sum + Ledger.floatFor(op, all),
                ),
              ),
              Icons.account_balance_wallet_outlined,
            ),
            summary(
              'Espèces en caisse',
              cdf(Ledger.cashFor(all)),
              Icons.payments_outlined,
            ),
            summary(
              'Opérations aujourd’hui',
              '${today.length}',
              Icons.swap_vert_rounded,
            ),
          ], minWidth: 205),
        ),
        const SizedBox(height: 24),
        sectionTitle('Float par opérateur'),
        const SizedBox(height: 12),
        metricGrid([
          for (final op in Operator.values)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  badge(op),
                  const SizedBox(height: 13),
                  Text(
                    cdf(Ledger.floatFor(op, all)),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Taux démo · ${op.ratePerThousand / 10} %'.replaceAll(
                      '.',
                      ',',
                    ),
                    style: const TextStyle(color: muted),
                  ),
                ],
              ),
            ),
        ], minWidth: 205),
        const SizedBox(height: 24),
        sectionTitle('Activité du jour'),
        const SizedBox(height: 12),
        dayMetrics(Totals(today)),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: sectionTitle('Transactions récentes')),
            TextButton(
              onPressed: () => setState(() => section = 1),
              child: const Text('Tout voir'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        transactionList(all.take(5).toList(), allowActions: false),
      ],
    );
  }

  Widget transactions() {
    final search = query.text.trim().toLowerCase();
    final filtered = entries
        .where(
          (entry) =>
              (operatorFilter == null || operatorFilter == entry.operator) &&
              (operationFilter == null || operationFilter == entry.operation) &&
              (entry.reference.toLowerCase().contains(search) ||
                  entry.operator.label.toLowerCase().contains(search) ||
                  entry.operation.label.toLowerCase().contains(search) ||
                  entry.amount.toString().contains(search)),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Transactions', 'Dépôts et retraits par opérateur', addButton),
        const SizedBox(height: 20),
        Panel(
          child: metricGrid([
            TextField(
              controller: query,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Rechercher',
                hintText: 'Référence ou montant',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer la recherche',
                        onPressed: () => setState(query.clear),
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
            DropdownButtonFormField<Operator>(
              value: operatorFilter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Opérateur'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tous les opérateurs'),
                ),
                for (final op in Operator.values)
                  DropdownMenuItem(value: op, child: Text(op.label)),
              ],
              onChanged: (value) => setState(() => operatorFilter = value),
            ),
            DropdownButtonFormField<Operation>(
              value: operationFilter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Type d’opération'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Tous les types'),
                ),
                for (final type in Operation.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: (value) => setState(() => operationFilter = value),
            ),
          ], minWidth: 190),
        ),
        const SizedBox(height: 16),
        Text(
          '${filtered.length} opération(s)',
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 8),
        transactionList(filtered, allowActions: true),
      ],
    );
  }

  Widget report() {
    final daily = onDate(reportDate);
    final totals = Totals(daily);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(
          'Rapport journalier',
          '${daily.length} opération(s) le ${dateLabel(reportDate)}',
          FilledButton.icon(
            onPressed: busy ? null : exportReport,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Exporter en PDF'),
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(dateLabel(reportDate)),
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: reportDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (mounted && date != null) setState(() => reportDate = date);
            },
          ),
        ),
        const SizedBox(height: 18),
        dayMetrics(totals),
        const SizedBox(height: 24),
        sectionTitle('Récapitulatif par opérateur'),
        const SizedBox(height: 12),
        metricGrid([
          for (final op in Operator.values)
            Panel(
              child: operatorReport(
                op,
                Totals(daily.where((entry) => entry.operator == op).toList()),
              ),
            ),
        ], minWidth: 205),
        const SizedBox(height: 24),
        sectionTitle('Opérations de la journée'),
        const SizedBox(height: 12),
        transactionList(daily, allowActions: false),
      ],
    );
  }

  Widget dayMetrics(Totals totals) => metricGrid([
    Panel(
      child: summary(
        'Dépôts',
        cdf(totals.volume(Operation.deposit)),
        Icons.south_west,
        dark: false,
      ),
    ),
    Panel(
      child: summary(
        'Retraits',
        cdf(totals.volume(Operation.withdrawal)),
        Icons.north_east,
        dark: false,
      ),
    ),
    Panel(
      child: summary(
        'Commissions estimées',
        cdf(totals.commissions),
        Icons.analytics_outlined,
        dark: false,
      ),
    ),
  ], minWidth: 205);

  Widget transactionList(
    List<Transaction> items, {
    required bool allowActions,
  }) {
    if (items.isEmpty) {
      return const Panel(
        child: Center(
          child: Text(
            'Aucune transaction à afficher.',
            style: TextStyle(color: muted),
          ),
        ),
      );
    }
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: [
          for (final (index, entry) in items.indexed) ...[
            if (index > 0) const Divider(height: 1, color: line),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: entry.operation == Operation.deposit
                    ? const Color(0xffe3f4eb)
                    : const Color(0xffffefdf),
                child: Icon(
                  entry.operation == Operation.deposit
                      ? Icons.south_west
                      : Icons.north_east,
                  size: 19,
                  color: navy,
                ),
              ),
              title: Text(
                '${entry.operation.label} · ${entry.operator.label}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${entry.reference} · ${dateLabel(entry.date)} ${timeLabel(entry.date)}',
                style: const TextStyle(color: muted),
              ),
              onTap: () => showDetails(entry, allowActions),
              trailing: Text(
                cdf(entry.amount),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> showDetails(Transaction entry, bool allowActions) async {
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
            Text('${entry.operation.label} · ${cdf(entry.amount)}'),
            Text('Commission estimée : ${cdf(entry.commission)}'),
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
              onPressed: () => Navigator.pop(dialogContext, 'delete'),
              child: const Text('Supprimer'),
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
    if (action == 'edit') await edit(entry);
    if (action == 'delete') await remove(entry);
  }
}

Widget sectionTitle(String label) => Text(
  label,
  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
);

Widget badge(Operator operator) {
  final (background, foreground) = operatorsTheme[operator]!;
  return DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        operator.label,
        style: TextStyle(color: foreground, fontWeight: FontWeight.bold),
      ),
    ),
  );
}

Widget summary(String label, String value, IconData icon, {bool dark = true}) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: dark ? const Color(0xff9ce7d6) : teal, size: 22),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(color: dark ? const Color(0xffd5e6ed) : muted),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: dark ? Colors.white : navy,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );

Widget operatorReport(Operator op, Totals totals) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    badge(op),
    const SizedBox(height: 10),
    Text('${totals.entries.length} opération(s)'),
    Text('Dépôts : ${cdf(totals.volume(Operation.deposit))}'),
    Text('Retraits : ${cdf(totals.volume(Operation.withdrawal))}'),
    Text('Commissions : ${cdf(totals.commissions)}'),
  ],
);

Widget metricGrid(List<Widget> children, {required double minWidth}) =>
    LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
            .floor()
            .clamp(1, children.length);
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
