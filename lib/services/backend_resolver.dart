import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'local_network.dart';

class BackendConnectionException implements Exception {
  const BackendConnectionException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Startup-only discovery. The caller pins the result for the app's lifetime.
class BackendResolver {
  BackendResolver({
    http.Client? client,
    this.timeout = const Duration(seconds: 2),
    bool? isWeb,
    TargetPlatform? platform,
    Uri? origin,
  }) : _client = client,
       _isWeb = isWeb ?? kIsWeb,
       _platform = platform ?? defaultTargetPlatform,
       _origin = origin ?? Uri.base;

  final http.Client? _client;
  final Duration timeout;
  final bool _isWeb;
  final TargetPlatform _platform;
  final Uri _origin;

  static String normalize(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const BackendConnectionException(
        'L’adresse du serveur est invalide.',
      );
    }
    return uri
        .replace(path: uri.path.isEmpty || uri.path == '/' ? '/api' : uri.path)
        .toString()
        .replaceFirst(RegExp(r'/+$'), '');
  }

  List<String> get candidates {
    // An HTTPS deployment must use its HTTPS origin (or an explicit override),
    // rather than making blocked mixed-content requests to a local HTTP server.
    if (_isWeb && _origin.scheme == 'https') {
      return ['${_origin.origin}/api'];
    }
    final hosts = <String>{
      if (_isWeb && isLocalNetworkHost(_origin.host)) _origin.host,
      if (!_isWeb && _platform == TargetPlatform.android) ...[
        '10.0.2.2',
        'testpc.local',
        'localhost',
      ] else ...[
        'localhost',
        'testpc.local',
        '10.0.2.2',
      ],
    };
    return [
      for (final host in hosts)
        for (final port in [3000, 8000]) 'http://$host:$port/api',
    ];
  }

  Future<String> resolve({String override = ''}) async {
    final urls = override.trim().isEmpty ? candidates : [normalize(override)];
    final client = _client ?? http.Client();
    try {
      // Probe concurrently with bounded waits, but select by stable priority,
      // not by response timing. No credentials are sent to discovery candidates.
      final reachable = await Future.wait(
        urls.map((url) async {
          try {
            final response = await client
                .get(
                  Uri.parse('$url/health'),
                  headers: {'Accept': 'application/json'},
                )
                .timeout(timeout);
            if (response.statusCode != 200) return false;
            final body = jsonDecode(response.body);
            return body is Map &&
                body['status'] == 'ok' &&
                body['service'] == 'mobile-agent-backend';
          } catch (_) {
            return false;
          }
        }),
      );
      for (var index = 0; index < urls.length; index++) {
        if (reachable[index]) return urls[index];
      }
      throw const BackendConnectionException(
        'Aucun serveur MobiFloat accessible. Vérifiez la connexion au réseau local et que le serveur est démarré, puis réessayez.',
      );
    } finally {
      if (_client == null) client.close();
    }
  }
}
