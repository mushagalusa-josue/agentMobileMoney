import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'session_storage.dart';

SessionStorage createSessionStorage({FlutterSecureStorage? storage}) =>
    SecureSessionStorage(storage ?? const FlutterSecureStorage());
