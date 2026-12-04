import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:agent_mobile_money/app.dart';
import 'package:agent_mobile_money/pages/login_page.dart';
import 'package:agent_mobile_money/pages/server_connection_page.dart';
import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/services/backend_resolver.dart';
import 'package:agent_mobile_money/services/session_storage.dart';

class MemoryStorage implements SessionStorage {
  final values = <String, String>{};
  @override
  Future<String?> read({required String key}) async => values[key];
  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

class ConnectionApi extends ApiClient {
  bool reachable = false;
  final addresses = <String>[];
  int restores = 0;
  @override
  Future<String?> lastServerAddress() async => 'http://192.168.1.20:3000/api';
  @override
  Future<void> connectToServer(String address) async {
    addresses.add(address);
    if (!reachable) throw const ApiError('Serveur inaccessible.');
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<ApiUser?> restore() async {
    restores++;
    return null;
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('normal Android development skips the manual IP screen', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final api = ConnectionApi();
    await tester.pumpWidget(MobiFloat(api: api));
    await tester.pumpAndSettle();
    expect(find.byType(ServerConnectionPage), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(api.restores, 1);
    expect(api.addresses, isEmpty);
  });
  testWidgets(
    'APK requires IP confirmation, validates input, retries and then opens login',
    (tester) async {
      final api = ConnectionApi();
      await tester.pumpWidget(MobiFloat(api: api, requireServerAddress: true));
      await tester.pumpAndSettle();
      expect(find.byType(ServerConnectionPage), findsOneWidget);
      expect(api.addresses, isEmpty);
      expect(api.restores, 0);
      expect(find.text('192.168.1.20'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '999.168.1.75');
      await tester.tap(find.text('Vérifier et continuer'));
      await tester.pumpAndSettle();
      expect(api.addresses, isEmpty);
      await tester.enterText(find.byType(TextFormField).first, '192.168.1.75');
      await tester.tap(find.text('Vérifier et continuer'));
      await tester.pumpAndSettle();
      expect(find.text('Serveur inaccessible.'), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      expect(api.restores, 0);
      api.reachable = true;
      await tester.tap(find.text('Vérifier et continuer'));
      await tester.pumpAndSettle();
      expect(api.addresses.last, 'http://192.168.1.75:3000/api');
      expect(find.byType(LoginPage), findsOneWidget);
      expect(api.restores, 1);
      await tester.tap(find.text('Modifier l’adresse IP du serveur'));
      await tester.pumpAndSettle();
      expect(find.byType(ServerConnectionPage), findsOneWidget);
    },
  );
  testWidgets(
    'connection form fits a small phone and supports an alternate port',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? connected;
      await tester.pumpWidget(
        MaterialApp(
          home: ServerConnectionPage(
            loadPreviousAddress: () async => null,
            onConnect: (url) async {
              connected = url;
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField).first, '10.0.2.2');
      await tester.enterText(find.byType(TextFormField).last, '8000');
      await tester.ensureVisible(find.text('Vérifier et continuer'));
      await tester.tap(find.text('Vérifier et continuer'));
      await tester.pumpAndSettle();
      expect(connected, 'http://10.0.2.2:8000/api');
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'manual connection probes only the entered server and cannot redirect a logged-in session',
    () async {
      final storage = MemoryStorage();
      final probes = <String>[];
      var reachable = true;
      final resolverClient = MockClient((request) async {
        probes.add(request.url.toString());
        return http.Response(
          jsonEncode({'status': 'ok', 'service': 'mobile-agent-backend'}),
          reachable ? 200 : 503,
        );
      });
      addTearDown(resolverClient.close);
      final api = ApiClient(
        sessionStorage: storage,
        backendResolver: BackendResolver(client: resolverClient),
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'accessToken': 'token',
              'user': {'id': 'client', 'name': 'Client', 'role': 'user'},
            }),
            200,
          ),
        ),
      );
      addTearDown(api.close);
      await api.connectToServer('http://192.168.1.75:3000/api');
      await api.initialize();
      expect(probes, ['http://192.168.1.75:3000/api/health']);
      expect(await api.lastServerAddress(), 'http://192.168.1.75:3000/api');
      reachable = false;
      await expectLater(
        api.connectToServer('http://192.168.1.76:3000/api'),
        throwsA(isA<ApiError>()),
      );
      expect(api.baseUrl, 'http://192.168.1.75:3000/api');
      expect(await api.lastServerAddress(), 'http://192.168.1.75:3000/api');
      await api.login('990000005', '000000', '+243');
      final previousProbes = probes.length;
      await expectLater(
        api.connectToServer('http://192.168.1.76:3000/api'),
        throwsA(isA<ApiError>()),
      );
      expect(probes.length, previousProbes);
      expect(api.baseUrl, 'http://192.168.1.75:3000/api');
    },
  );
}
