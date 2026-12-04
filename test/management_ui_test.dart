import 'package:agent_mobile_money/widgets/dashboard_cards.dart';
import 'package:agent_mobile_money/widgets/panel.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:agent_mobile_money/theme/app_colors.dart';
import 'package:agent_mobile_money/widgets/operator_editor_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/pages/managed_accounts_page.dart';
import 'package:agent_mobile_money/pages/connected_dashboard_page.dart';
import 'package:agent_mobile_money/widgets/connected_adjustment_form.dart';
import 'package:agent_mobile_money/widgets/history_filters_dialog.dart';
import 'package:agent_mobile_money/widgets/workspace_scaffold.dart';

const operator = <String, dynamic>{
  'id': 'operator-1',
  'name': 'Airtel',
  'country': 'DRC',
  'usersByRole': {'admin': 2, 'agent': 3, 'user': 4},
  'realActualCash': {'USD': 100000, 'CDF': 1000000},
  'electronicActualBalance': {'USD': 100000, 'CDF': 1000000},
  'feesCollected': {'USD': 12.5, 'CDF': 1350},
};
ApiUser user(String role) => ApiUser({
  'id': 'actor',
  'name': 'Test',
  'role': role,
  'operatorId': role == 'superAdmin' ? null : 'operator-1',
});

class FakeApi extends ApiClient {
  final calls = <({String path, Map<String, String> query})>[];
  Json? submitted;
  @override
  Future<List<Json>> allPages(String path, Map<String, String> query) async {
    calls.add((path: path, query: query));
    if (path == '/operators') return [operator];
    return [];
  }

  @override
  Future<dynamic> request(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    bool authenticated = true,
  }) async {
    submitted = body;
    return {'id': 'saved'};
  }
}

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    testWidgets('dashboard and navigation fit $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final capture = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: MaterialApp(
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: teal,
                primary: teal,
                onSurface: navy,
              ),
              scaffoldBackgroundColor: canvas,
            ),
            home: WorkspaceScaffold(
              index: 0,
              onSelect: (_) {},
              busy: false,
              onSignOut: () {},
              showAgents: true,
              showSettings: true,
              children: [
                ConnectedDashboardPage(
                  user: user('superAdmin'),
                  dashboard: {
                    'operators': [
                      operator,
                      {...operator, 'id': 'operator-2', 'name': 'Orange'},
                    ],
                  },
                  busy: false,
                  loading: false,
                  error: null,
                  onRefresh: () {},
                  onTransaction: () {},
                  onCreateClient: () {},
                  onAdjust: (_) {},
                  onReceipt: (_) {},
                ),
                const SizedBox(),
                const SizedBox(),
                const SizedBox(),
                const SizedBox(),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Admins : 2'), findsWidgets);
      expect(find.text('Agents : 3'), findsWidgets);
      expect(find.text('Clients : 4'), findsWidgets);
      expect(find.text('Frais encaissés (cumul)'), findsWidgets);
      expect(find.text('12,50 USD'), findsWidgets);
      expect(find.textContaining('350,00 CDF'), findsWidgets);
      final cards = find.byType(BalanceCard);
      final physical = tester.getRect(cards.at(0));
      final electronic = tester.getRect(cards.at(1));
      expect(physical.height, closeTo(electronic.height, 0.1));
      if (size.width < 600) {
        final operatorRect = tester.getRect(
          find.byType(OperatorBalanceCard).first,
        );
        final panel = tester.getRect(
          find.descendant(of: cards.first, matching: find.byType(Panel)),
        );
        expect(panel.left, closeTo(operatorRect.left + 21, 0.1));
        expect(panel.right, closeTo(operatorRect.right - 21, 0.1));
        expect(physical.left, electronic.left);
        expect(physical.width, electronic.width);
        expect(electronic.top, greaterThanOrEqualTo(physical.bottom));
      } else {
        expect(physical.top, electronic.top);
        expect(electronic.left, closeTo(physical.right + 12, 0.1));
        expect(physical.width, electronic.width);
      }

      final labels = tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .destinations
          .cast<NavigationDestination>()
          .map((d) => d.label)
          .toList();
      expect(labels.sublist(3), ['Utilisateurs', 'Paramètres']);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('CAPTURE_UI')) {
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final image =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            'build/ui-preview/dashboard-${size.width.toInt()}.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
  for (final role in ['superAdmin', 'admin']) {
    testWidgets('$role sees permitted management tabs and admin creation', (
      tester,
    ) async {
      final api = FakeApi();
      addTearDown(api.close);
      tester.view.physicalSize = role == 'admin'
          ? const Size(320, 568)
          : const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ManagedAccountsPage(
              api: api,
              user: user(role),
              operators: [operator],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Opérateurs'),
        role == 'superAdmin' ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Admins'));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter un administrateur'), findsOneWidget);
      expect(api.calls.last.query['role'], 'admin');
      if (role == 'admin')
        expect(api.calls.last.query['operatorId'], 'operator-1');
      final filterRect = tester.getRect(
        find.widgetWithText(OutlinedButton, 'Filtres'),
      );
      final searchRect = tester.getRect(find.byType(TextField));
      expect(filterRect.right + 8, closeTo(searchRect.left, 0.1));
      expect(filterRect.center.dy, closeTo(searchRect.center.dy, 0.1));
      expect(
        searchRect.right,
        closeTo(tester.view.physicalSize.width - 16, 0.1),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Filtres'));
      await tester.pumpAndSettle();
      expect(
        find.text('Opérateur'),
        role == 'superAdmin' ? findsOneWidget : findsNothing,
      );
      expect(find.text('Date de création'), findsOneWidget);
    });
  }
  testWidgets('replenishment requires operator before other inputs', (
    tester,
  ) async {
    final api = FakeApi();
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectedAdjustmentForm(api: api, operators: [operator]),
        ),
      ),
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmer'))
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).first).enabled,
      isFalse,
    );
    await tester.tap(find.text('Opérateur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Airtel').last);
    await tester.pumpAndSettle();
    expect(api.calls.last.query, {'operatorId': 'operator-1'});
    expect(
      tester.widget<TextField>(find.byType(TextField).first).enabled,
      isTrue,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmer'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Balance physique de l’opérateur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Balance physique de l’agent').last);
    await tester.pumpAndSettle();
    expect(find.text('Agent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('adjustment filters omit reason and report mode omits dates', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HistoryFiltersDialog(
          initial: const {},
          adjustments: true,
          showDates: false,
          loadNames: () async => {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Motif'), findsNothing);
    expect(find.byIcon(Icons.date_range), findsNothing);
    expect(find.text('Devise'), findsOneWidget);
  });
  testWidgets('operator creation sends validated optional initial balances', (
    tester,
  ) async {
    final api = FakeApi();
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<Json>(
                context: context,
                builder: (_) => OperatorEditorDialog(api: api),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Test opérateur');
    await tester.enterText(find.byType(TextFormField).at(1), 'DRC');
    await tester.enterText(find.byType(TextFormField).at(2), '99, 98');
    await tester.enterText(find.byType(TextFormField).at(3), '10');
    await tester.enterText(find.byType(TextFormField).at(4), '2000');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(api.submitted, {
      'name': 'Test opérateur',
      'country': 'DRC',
      'specificNumbers': ['99', '98'],
      'realInitialCash': {'cashInUsd': 10, 'cashInCdf': 2000},
    });
    expect(find.text('Ouvrir'), findsOneWidget);
  });
}
