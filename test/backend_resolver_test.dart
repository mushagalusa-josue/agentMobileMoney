import 'package:agent_mobile_money/services/session_storage.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:agent_mobile_money/services/backend_resolver.dart';
import 'package:agent_mobile_money/services/api_client.dart';

http.Response healthy() => http.Response(
  jsonEncode({'status': 'ok', 'service': 'mobile-agent-backend'}),
  200,
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'LAN IP pages use the same backend host before device-local addresses',
    () async {
      final client = MockClient(
        (request) async =>
            request.url.host == '192.168.1.75' && request.url.port == 3000
            ? healthy()
            : http.Response('', 503),
      );
      addTearDown(client.close);
      final resolver = BackendResolver(
        client: client,
        isWeb: true,
        origin: Uri.parse('http://192.168.1.75:8080'),
      );
      expect(resolver.candidates.take(2), [
        'http://192.168.1.75:3000/api',
        'http://192.168.1.75:8000/api',
      ]);
      expect(await resolver.resolve(), 'http://192.168.1.75:3000/api');
      for (final host in [
        '192.168.1.75',
        '10.20.30.40',
        '172.16.0.2',
        'tespc.local',
      ]) {
        expect(
          usesHttpLanStorage(
            isSecureContext: false,
            location: Uri.parse('http://$host:8080'),
          ),
          true,
        );
      }
      for (final host in [
        'example.com',
        '192.168.999.1',
        '172.32.0.1',
        '8.8.8.8',
      ]) {
        expect(
          usesHttpLanStorage(
            isSecureContext: false,
            location: Uri.parse('http://$host:8080'),
          ),
          false,
        );
      }
    },
  );
  test(
    'HTTP browser storage exception is limited to the local testing host',
    () {
      expect(
        usesHttpLanStorage(
          isSecureContext: false,
          location: Uri.parse('http://testpc.local:8080'),
        ),
        true,
      );
      expect(
        usesHttpLanStorage(
          isSecureContext: true,
          location: Uri.parse('https://testpc.local'),
        ),
        false,
      );
      expect(
        usesHttpLanStorage(
          isSecureContext: false,
          location: Uri.parse('http://example.com'),
        ),
        false,
      );
      expect(
        usesHttpLanStorage(
          isSecureContext: true,
          location: Uri.parse('http://localhost:8080'),
        ),
        false,
      );
    },
  );
  test(
    'discovers both ports and prioritizes emulator or browser LAN hosts',
    () {
      final desktop = BackendResolver(
        isWeb: false,
        platform: TargetPlatform.windows,
      );
      expect(desktop.candidates.first, 'http://localhost:3000/api');
      for (final host in ['localhost', '10.0.2.2', 'testpc.local']) {
        for (final port in [3000, 8000])
          expect(desktop.candidates, contains('http://$host:$port/api'));
      }
      expect(
        BackendResolver(
          isWeb: false,
          platform: TargetPlatform.android,
        ).candidates.first,
        'http://10.0.2.2:3000/api',
      );
      expect(
        BackendResolver(
          isWeb: true,
          origin: Uri.parse('http://testpc.local:8080'),
        ).candidates.first,
        'http://testpc.local:3000/api',
      );
      expect(
        BackendResolver(
          isWeb: true,
          origin: Uri.parse('https://example.com'),
        ).candidates,
        ['https://example.com/api'],
      );
    },
  );
  test(
    'selects by priority and checks the application health signature',
    () async {
      final client = MockClient((request) async {
        if (request.url.host == 'localhost' && request.url.port == 3000)
          return http.Response('{"status":"ok","service":"other-app"}', 200);
        if (request.url.host == 'localhost' && request.url.port == 8000)
          return healthy();
        return http.Response('not json', 200);
      });
      addTearDown(client.close);
      final resolver = BackendResolver(
        client: client,
        isWeb: false,
        platform: TargetPlatform.windows,
      );
      expect(await resolver.resolve(), 'http://localhost:8000/api');
    },
  );
  test('explicit URL overrides are the only probed endpoint', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return healthy();
    });
    addTearDown(client.close);
    expect(
      await BackendResolver(
        client: client,
      ).resolve(override: 'https://api.example.com/api/'),
      'https://api.example.com/api',
    );
    expect(requests.map((url) => url.toString()).toList(), [
      'https://api.example.com/api/health',
    ]);
    expect(
      () => BackendResolver.normalize('file:///bad'),
      throwsA(isA<BackendConnectionException>()),
    );
  });
  test(
    'unresponsive probes time out while a reachable LAN backend is selected',
    () async {
      final hung = Completer<http.Response>();
      final client = MockClient((request) async {
        if (request.url.host == 'testpc.local' && request.url.port == 3000)
          return healthy();
        return hung.future;
      });
      addTearDown(client.close);
      final resolver = BackendResolver(
        client: client,
        isWeb: false,
        platform: TargetPlatform.windows,
        timeout: const Duration(milliseconds: 30),
      );
      expect(await resolver.resolve(), 'http://testpc.local:3000/api');
      hung.complete(http.Response('', 503));
    },
  );
  test(
    'failed initialization can retry, successful resolution stays pinned across failures',
    () async {
      var available = false;
      var probes = 0;
      final probeClient = MockClient((request) async {
        probes++;
        return available &&
                request.url.host == 'localhost' &&
                request.url.port == 3000
            ? healthy()
            : http.Response('', 503);
      });
      final transport = MockClient((request) async {
        throw http.ClientException('offline');
      });
      addTearDown(probeClient.close);
      final api = ApiClient(
        client: transport,
        backendResolver: BackendResolver(
          client: probeClient,
          isWeb: false,
          platform: TargetPlatform.windows,
        ),
      );
      addTearDown(api.close);
      await expectLater(api.initialize(), throwsA(isA<ApiError>()));
      available = true;
      await Future.wait([api.initialize(), api.initialize()]);
      expect(api.baseUrl, 'http://localhost:3000/api');
      expect(probes, 12);
      available = false;
      await expectLater(
        api.request('GET', '/health', authenticated: false),
        throwsA(isA<ApiError>()),
      );
      await api.initialize();
      expect(probes, 12);
      expect(api.baseUrl, 'http://localhost:3000/api');
    },
  );
}
