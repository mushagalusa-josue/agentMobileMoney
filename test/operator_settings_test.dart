import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/pages/connected_settings_page.dart';
import 'package:agent_mobile_money/widgets/operator_settings_dialog.dart';

const settings = <String, dynamic>{
  'allowedCurrencies': ['CDF', 'USD'],
  'exchangeRate': 2500,
  'clientWithdrawFee': 1,
  'clientToClientTransactionFee': 2,
};
const operators = <Json>[
  {'id': 'operator-1', 'name': 'Orange'},
];
void main() {
  testWidgets('operator admin edits settings directly without operator card', (
    tester,
  ) async {
    Json? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectedSettingsPage(
            operators: operators,
            loading: false,
            error: null,
            onRefresh: null,
            onEdit: null,
            direct: true,
            settings: settings,
            onSave: (changes) async => saved = {...changes},
          ),
        ),
      ),
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Devises autorisées'), findsOneWidget);
    expect(find.text('Taux d’échange'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '2700');
    await tester.enterText(find.byType(TextFormField).at(1), '1,25');
    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(saved, {'exchangeRate': 2700, 'clientWithdrawFee': 1.25});
    expect(find.text('Paramètres'), findsOneWidget);
  });
  testWidgets('super admin still selects an operator and saves the dialog', (
    tester,
  ) async {
    Json? saved;
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ConnectedSettingsPage(
              operators: operators,
              loading: false,
              error: null,
              onRefresh: null,
              onEdit: (id) async {
                selected = id;
                saved = await showDialog<Json>(
                  context: context,
                  builder: (_) =>
                      const OperatorSettingsDialog(settings: settings),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('Orange'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text('Orange'));
    await tester.pumpAndSettle();
    expect(selected, 'operator-1');
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), '3');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(saved, {'clientToClientTransactionFee': 3});
    expect(find.byType(AlertDialog), findsNothing);
  });
}
