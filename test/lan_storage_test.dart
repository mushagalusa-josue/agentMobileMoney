import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:agent_mobile_money/services/api_client.dart';
import 'package:agent_mobile_money/services/session_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final persistent = <String, String>{};
  LanSessionStorage createStore() => LanSessionStorage(
    readPersistent: (key) => persistent[key],
    writePersistent: (key, value) => persistent[key] = value,
    deletePersistent: (key) {
      persistent.remove(key);
    },
  );
  test(
    'LAN browser tokens are memory-only while password-free retries survive a new session',
    () async {
      const base = 'http://testpc.local:3000/api';
      const userData = {
        'id': '00000000-0000-4000-8000-000000000001',
        'name': 'LAN client',
        'role': 'user',
        'operatorId': '00000000-0000-4000-8000-000000000002',
      };
      const pendingKey =
          'mobifloat.pending.$base.00000000-0000-4000-8000-000000000001';
      const tokenKey = 'mobifloat.server.jwt.$base';
      final storage = createStore();
      final api = ApiClient(
        baseUrl: base,
        sessionStorage: storage,
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({'accessToken': 'secret-token', 'user': userData}),
            200,
          ),
        ),
      );
      final reopened = ApiClient(baseUrl: base, sessionStorage: createStore());
      addTearDown(api.close);
      addTearDown(reopened.close);
      addTearDown(() => storage.delete(key: pendingKey));
      final user = await api.login('990000005', '000000', '+243');
      expect(await storage.read(key: tokenKey), 'secret-token');
      expect(persistent['mobifloat.lan.$tokenKey'], isNull);
      expect(await reopened.restore(), isNull);
      final pending = await api.createPending(
        user,
        receiver: '00000000-0000-4000-8000-000000000003',
        type: 'clientToClientTransaction',
        amount: 10,
        currency: 'CDF',
      );
      expect(await reopened.pending(user), pending);
      expect(
        jsonEncode(await reopened.pending(user)),
        isNot(contains('password')),
      );
      expect(
        jsonEncode(await reopened.pending(user)),
        isNot(contains('secret-token')),
      );
      await api.clearPending(user);
      expect(await reopened.pending(user), isNull);
    },
  );
}
