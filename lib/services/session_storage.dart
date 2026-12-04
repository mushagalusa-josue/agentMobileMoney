import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'local_network.dart';

bool usesHttpLanStorage({
  required bool isSecureContext,
  required Uri location,
}) =>
    !isSecureContext &&
    location.scheme == 'http' &&
    isLocalNetworkHost(location.host);

abstract interface class SessionStorage {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
}

class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage(this.storage);
  final FlutterSecureStorage storage;
  @override
  Future<String?> read({required String key}) => storage.read(key: key);
  @override
  Future<void> write({required String key, required String value}) =>
      storage.write(key: key, value: value);
  @override
  Future<void> delete({required String key}) => storage.delete(key: key);
}

/// Plain-HTTP local testing cannot use WebCrypto. Tokens stay in memory;
/// only password-free pending transaction metadata survives browser reloads.
/// HTTPS and native builds continue to use the existing secure storage.
class LanSessionStorage implements SessionStorage {
  LanSessionStorage({
    required this.readPersistent,
    required this.writePersistent,
    required this.deletePersistent,
  });
  final String? Function(String key) readPersistent;
  final void Function(String key, String value) writePersistent;
  final void Function(String key) deletePersistent;
  final _tokens = <String, String>{};
  bool _pending(String key) => key.startsWith('mobifloat.pending.');
  String _key(String key) => 'mobifloat.lan.$key';

  @override
  Future<String?> read({required String key}) async =>
      _pending(key) ? readPersistent(_key(key)) : _tokens[key];

  @override
  Future<void> write({required String key, required String value}) async {
    if (_pending(key)) {
      writePersistent(_key(key), value);
    } else {
      _tokens[key] = value;
    }
  }

  @override
  Future<void> delete({required String key}) async {
    if (_pending(key)) {
      deletePersistent(_key(key));
    } else {
      _tokens.remove(key);
    }
  }
}
