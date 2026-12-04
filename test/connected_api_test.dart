import 'dart:async';
import 'dart:convert';

import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/services/connected_report.dart';
import 'package:agent_mobile_money/services/server_money.dart';
import 'package:agent_mobile_money/widgets/connected_transaction_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'http://localhost:3000/api';
const _user = {
  'id': '00000000-0000-4000-8000-000000000001',
  'name': 'Agent',
  'role': 'agent',
  'operatorId': '00000000-0000-4000-8000-000000000002',
};
const _clientId = '00000000-0000-4000-8000-000000000003';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets(
    'une confirmation 401 vérifie la session et garde une demande incertaine',
    (tester) async {
      final requests = <Json>[];
      var checks = 0;
      final api = ApiClient(
        baseUrl: _base,
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/login') {
            return _json({'accessToken': 'token', 'user': _user});
          }
          if (request.url.path == '/api/auth/me') {
            checks++;
            return _json(_user);
          }
          if (request.method == 'GET') {
            if (request.url.path == '/api/operations/transactions') {
              return _json([]);
            }
            expect(request.url.path, '/api/users');
            expect(request.url.queryParameters['role'], 'user');
            return _json([
              {'id': _clientId, 'name': 'Client Démo', 'role': 'user'},
            ]);
          }
          if (request.url.path ==
              '/api/operations/transactions/recipient-lookup') {
            final lookup = jsonDecode(request.body) as Json;
            expect(lookup['phoneNumber'], '990000005');
            expect(lookup['transactionType'], 'clientDeposit');
            return _json({
              'id': _clientId,
              'name': 'Client Démo',
              'phoneNumber': '990000005',
              'countryNumberPrefix': '+243',
            });
          }
          requests.add(jsonDecode(request.body) as Json);
          return requests.length == 1
              ? _json({'message': 'Unavailable'}, 503)
              : _json({'message': 'Invalid transaction password'}, 401);
        }),
      );
      addTearDown(api.close);
      final user = (await tester.runAsync(
        () => api.login('990000003', '000000', '+243'),
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConnectedTransactionForm(
              api: api,
              user: user,
              settings: const {
                'allowedCurrencies': ['CDF', 'USD'],
                'exchangeRate': 2500,
              },
              pending: null,
              verifySession: () async => (await api.me()).id == user.id,
            ),
          ),
        ),
      );
      final fields = find.byType(TextFormField);
      expect(find.text('Devise des espèces : USD'), findsNothing);
      await tester.tap(find.text('Espèces dans une autre devise'));
      await tester.pumpAndSettle();
      expect(find.text('Devise des espèces : USD'), findsOneWidget);
      await tester.tap(find.text('Espèces dans une autre devise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechercher un client par numéro'));
      await tester.pumpAndSettle();
      expect(
        find.text('Premier transfert : utiliser un identifiant'),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField).last, '990000005');
      await tester.tap(find.text('Rechercher'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Client Démo'));
      await tester.pumpAndSettle();
      expect(find.text('Client sélectionné'), findsOneWidget);
      expect(find.text('Client Démo'), findsOneWidget);
      await tester.enterText(fields.at(0), '100');
      await tester.ensureVisible(fields.at(1));
      await tester.enterText(fields.at(1), '000000');
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();
      expect(find.text('Réessayer'), findsOneWidget);
      await tester.enterText(fields.at(1), '000001');
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(checks, 1);
      expect(requests.last['requestId'], requests.first['requestId']);
      expect(requests.last['transactionAmount'], 100);
      expect(requests.last['receivingPersonId'], _clientId);
      expect(requests.last.containsKey('cashCurrency'), isFalse);
      expect(find.text('Réessayer'), findsOneWidget);
    },
  );

  test(
    'préserve les zéros du mot de passe et restaure puis révoque le stockage local',
    () async {
      final transport = MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          final body = jsonDecode(request.body) as Json;
          expect(body['password'], '000000');
          expect(body['countryNumberPrefix'], '+243');
          expect(request.headers['Authorization'], isNull);
          return _json({'accessToken': 'token', 'user': _user}, 201);
        }
        expect(request.url.path, '/api/auth/me');
        expect(request.headers['Authorization'], 'Bearer token');
        return _json(_user);
      });
      final first = ApiClient(baseUrl: _base, client: transport);
      expect((await first.login('990000003', '000000', '+243')).role, 'agent');
      final reopened = ApiClient(baseUrl: _base, client: transport);
      expect((await reopened.restore())!.operatorId, _user['operatorId']);
      await reopened.signOut();
      expect(await first.restore(), isNull);
      transport.close();
    },
  );

  test(
    'un résultat incertain conserve la même demande sans mot de passe',
    () async {
      final seen = <Json>[];
      final transport = MockClient((request) async {
        if (request.url.path == '/api/auth/login')
          return _json({'accessToken': 'token', 'user': _user});
        if (request.url.path == '/api/auth/me') return _json(_user);
        expect(request.url.path, '/api/operations/transactions');
        seen.add(jsonDecode(request.body) as Json);
        if (seen.length == 1) throw TimeoutException('perdu');
        return _json({'id': 'recu', 'cashAmount': 25000, 'fees': 0}, 201);
      });
      final api = ApiClient(baseUrl: _base, client: transport);
      final user = await api.login('990000003', '000000', '+243');
      final pending = await api.createPending(
        user,
        receiver: _clientId,
        type: 'clientDeposit',
        amount: 10,
        currency: 'USD',
        cashCurrency: 'CDF',
      );
      await expectLater(
        api.sendTransaction(pending, '000000'),
        throwsA(
          isA<ApiError>().having((error) => error.uncertain, 'uncertain', true),
        ),
      );
      final reopened = ApiClient(baseUrl: _base, client: transport);
      await reopened.restore();
      final restored = (await reopened.pending(user))!;
      expect(restored, pending);
      expect(restored, isNot(contains('password')));
      expect(
        (await reopened.sendTransaction(restored, '012345'))['id'],
        'recu',
      );
      final originals = Map.of(seen.first)..remove('password');
      final retry = Map.of(seen.last)..remove('password');
      expect(retry, originals);
      expect(retry['cashCurrency'], 'CDF');
      expect(seen.last['password'], '012345');
      await reopened.clearPending(user);
      expect(await api.pending(user), isNull);
      transport.close();
    },
  );

  test(
    'charge toutes les pages, transmet les filtres et produit le PDF',
    () async {
      final filters = dayFilters(DateTime(2026, 12, 2));
      final offsets = <String>[];
      final transport = MockClient((request) async {
        if (request.url.path == '/api/auth/login')
          return _json({'accessToken': 'token', 'user': _user});
        expect(request.url.path, '/api/operations/transactions');
        final query = request.url.queryParameters;
        expect(query['from'], filters['from']);
        expect(query['to'], filters['to']);
        expect(query['limit'], '100');
        offsets.add(query['offset']!);
        return _json([
          for (var i = 0; i < (query['offset'] == '0' ? 100 : 1); i++)
            {
              'id': '${query['offset']}-$i',
              'transactionType': 'clientDeposit',
              'transactionAmount': 10,
              'transactionCurrency': 'USD',
              'cashAmount': 25000,
              'cashCurrency': 'CDF',
              'fees': 0,
              'feeCurrency': 'USD',
            },
        ]);
      });
      final api = ApiClient(baseUrl: _base, client: transport);
      addTearDown(api.close);
      await api.login('990000003', '000000', '+243');
      final transactions = await api.allPages(transactionsPath, filters);
      expect(offsets, ['0', '100']);
      expect(transactions.length, 101);
      final pdf = await connectedReport(DateTime(2026, 12, 2), transactions);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      expect(cashPreview(10, 'USD', 'CDF', 2500), 25000);
      expect(cashPreview(25000, 'CDF', 'USD', 2500), 10);
      expect(feePreview(10, 1.5), 0.15);
    },
  );
}
