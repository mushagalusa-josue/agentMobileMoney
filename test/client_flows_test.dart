import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/widgets/connected_transaction_form.dart';
import 'package:agent_mobile_money/pages/connected_workspace.dart';
import 'package:agent_mobile_money/widgets/workspace_scaffold.dart';

const actor = {
  'id': '00000000-0000-4000-8000-000000000001',
  'name': 'Client',
  'role': 'user',
  'operatorId': '00000000-0000-4000-8000-000000000002',
};
const recipientId = '00000000-0000-4000-8000-000000000003';
http.Response json(Object value, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(value)), status);
void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final transfer in [false, true]) {
    testWidgets(
      transfer
          ? 'client transfer uses phone, transfer fees and no cash currency'
          : 'withdrawal finds the agent by phone',
      (tester) async {
        Json? submitted;
        Json? lookup;
        final api = ApiClient(
          baseUrl: 'http://localhost:3000/api',
          client: MockClient((request) async {
            final body = request.body.isEmpty
                ? <String, dynamic>{}
                : jsonDecode(request.body) as Json;
            if (request.url.path.endsWith('/auth/login'))
              return json({'accessToken': 'token', 'user': actor});
            if (request.url.path.endsWith('/recipient-lookup')) {
              lookup = body;
              return json({
                'id': recipientId,
                'name': 'Destinataire trouvé',
                'phoneNumber': '990000006',
                'countryNumberPrefix': '+243',
              });
            }
            submitted = body;
            // Keep the form open so its retained request can be inspected without a financial operation.
            return json({'message': 'Unavailable'}, 503);
          }),
        );
        addTearDown(api.close);
        final user = (await tester.runAsync(
          () => api.login('990000005', '000000', '+243'),
        ))!;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConnectedTransactionForm(
                api: api,
                user: user,
                settings: const {
                  'allowedCurrencies': ['CDF', 'USD'],
                  'clientWithdrawFee': 1,
                  'clientToClientTransactionFee': 2,
                },
                pending: null,
                verifySession: () async => true,
                initialType: transfer ? 'clientToClientTransaction' : null,
              ),
            ),
          ),
        );
        if (transfer) {
          expect(find.text('Montant à transférer'), findsOneWidget);
          expect(find.text('Espèces dans une autre devise'), findsNothing);
        }
        await tester.tap(
          find.text(
            transfer
                ? 'Rechercher un client par numéro'
                : 'Saisir le numéro de l’agent',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rechercher par nom'), findsNothing);
        await tester.enterText(find.byType(TextField).last, '990000006');
        await tester.tap(find.text('Rechercher'));
        await tester.pumpAndSettle();
        expect(lookup, {
          'phoneNumber': '990000006',
          'countryNumberPrefix': '+243',
          'transactionType': transfer
              ? 'clientToClientTransaction'
              : 'clientWithdraw',
        });
        await tester.tap(find.text('Destinataire trouvé'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).at(0), '100');
        await tester.pumpAndSettle();
        expect(
          find.text(
            transfer ? 'Frais estimés : 2,00 CDF' : 'Frais estimés : 1,00 CDF',
          ),
          findsOneWidget,
        );
        await tester.ensureVisible(find.byType(TextFormField).at(1));
        await tester.enterText(find.byType(TextFormField).at(1), '000000');
        await tester.tap(find.text('Confirmer'));
        await tester.pumpAndSettle();
        expect(
          submitted?['transactionType'],
          transfer ? 'clientToClientTransaction' : 'clientWithdraw',
        );
        expect(submitted?['receivingPersonId'], recipientId);
        expect(submitted?['sendingPersonId'], actor['id']);
        expect(submitted?['password'], '000000');
        expect(submitted?.containsKey('cashCurrency'), false);
        final pending = await tester.runAsync(() => api.pending(user));
        expect(pending?['requestId'], submitted?['requestId']);
        expect(pending?.containsKey('password'), false);
        // Reopening must preserve the transaction type as well as its request ID.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConnectedTransactionForm(
                api: api,
                user: user,
                settings: const {
                  'allowedCurrencies': ['CDF', 'USD'],
                },
                pending: pending,
                verifySession: () async => true,
              ),
            ),
          ),
        );
        expect(
          find.text(transfer ? 'Transfert entre clients' : 'Retrait client'),
          findsOneWidget,
        );
        expect(find.text('Réessayer'), findsOneWidget);
      },
    );
  }
  testWidgets('client workspace has no report page and exposes transfer', (
    tester,
  ) async {
    final api = ApiClient(
      baseUrl: 'http://localhost:3000/api',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login'))
          return json({'accessToken': 'token', 'user': actor});
        if (request.url.path.contains('/dashboards/'))
          return json({
            'userBalance': {'CDF': 0, 'USD': 0},
          });
        if (request.url.path.contains('/operator-settings/'))
          return json({
            'allowedCurrencies': ['CDF', 'USD'],
          });
        return json([]);
      }),
    );
    addTearDown(api.close);
    final user = (await tester.runAsync(
      () => api.login('990000005', '000000', '+243'),
    ))!;
    await tester.pumpWidget(
      MaterialApp(
        home: ConnectedWorkspace(api: api, user: user, onSignOut: () async {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rapport'), findsNothing);
    expect(find.byType(WorkspaceScaffold), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(2),
    );
    expect(find.text('Transférer à un client'), findsOneWidget);
    await tester.tap(find.text('Transférer à un client'));
    // The workspace progress bar remains animated while its modal is open.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Montant à transférer'), findsOneWidget);
  });
}
