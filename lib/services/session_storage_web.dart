import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web/web.dart' as web;
import 'session_storage.dart';

SessionStorage createSessionStorage({FlutterSecureStorage? storage}) {
  if (storage == null &&
      usesHttpLanStorage(
        isSecureContext: web.window.isSecureContext,
        location: Uri.parse(web.window.location.href),
      )) {
    return LanSessionStorage(
      readPersistent: (key) => web.window.localStorage.getItem(key),
      writePersistent: (key, value) =>
          web.window.localStorage.setItem(key, value),
      deletePersistent: (key) => web.window.localStorage.removeItem(key),
    );
  }
  return SecureSessionStorage(storage ?? const FlutterSecureStorage());
}
