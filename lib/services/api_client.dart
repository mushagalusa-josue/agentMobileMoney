import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;

class ApiError implements Exception {
  const ApiError(this.message, {this.status, this.uncertain = false});

  final String message;
  final int? status;
  final bool uncertain;

  @override
  String toString() => message;
}

class ApiUser {
  ApiUser(Json json)
    : id = json['id'] as String,
      name = json['name'] as String,
      role = json['role'] as String,
      operatorId = json['operatorId'] as String?;

  final String id;
  final String name;
  final String role;
  final String? operatorId;

  bool get manages => role == 'admin' || role == 'superAdmin';

  String get roleLabel => switch (role) {
    'agent' => 'Agent',
    'user' => 'Client',
    'admin' => 'Administrateur opérateur',
    'superAdmin' => 'Super administrateur',
    _ => role,
  };
}

class ApiClient {
  ApiClient({
    http.Client? client,
    FlutterSecureStorage? storage,
    String? baseUrl,
  }) : _http = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage(),
       _baseUrl = (baseUrl ?? const String.fromEnvironment('API_BASE_URL'))
           .replaceFirst(RegExp(r'/+$'), '');

  String get _tokenKey => 'mobifloat.server.jwt.$_baseUrl';
  final http.Client _http;
  final FlutterSecureStorage _storage;
  final String _baseUrl;
  String? _token;

  void close() => _http.close();

  Future<ApiUser?> restore() async {
    _token = await _storage.read(key: _tokenKey);
    if (_token == null) return null;
    try {
      return await me();
    } on ApiError catch (error) {
      if (error.status != 401) rethrow;
      await signOut();
      return null;
    }
  }

  Future<ApiUser> login(
    String identifier,
    String password,
    String prefix,
  ) async {
    final result =
        await request(
              'POST',
              '/auth/login',
              authenticated: false,
              body: {
                'identifier': identifier.trim(),
                'password': password,
                'countryNumberPrefix': prefix.trim(),
              },
            )
            as Json;
    final user = ApiUser(result['user'] as Json);
    final token = result['accessToken'] as String;
    await _storage.write(key: _tokenKey, value: token);
    _token = token;
    return user;
  }

  Future<ApiUser> me() async =>
      ApiUser(await request('GET', '/auth/me') as Json);

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    _token = null;
  }

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, String>? query,
    Json? body,
    bool authenticated = true,
  }) async {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !{'http', 'https'}.contains(base.scheme) ||
        base.host.isEmpty) {
      throw const ApiError(
        'Configurez API_BASE_URL avec une URL HTTP ou HTTPS.',
      );
    }
    if (authenticated && _token == null) {
      throw const ApiError('Session expirée.', status: 401);
    }
    final request = http.Request(
      method,
      Uri.parse('$_baseUrl$path').replace(queryParameters: query),
    )..headers['Accept'] = 'application/json';
    if (authenticated) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiError(
        'Le serveur ne répond pas à temps.',
        uncertain: true,
      );
    } on http.ClientException {
      throw const ApiError(
        'Impossible de joindre le serveur. Vérifiez la connexion et l’URL.',
        uncertain: true,
      );
    }
    dynamic data;
    if (response.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          throw const ApiError(
            'Réponse du serveur illisible.',
            uncertain: true,
          );
        }
      }
    }
    final status = response.statusCode;
    if (status < 200 || status >= 300) {
      final message = data is Map ? data['message'] : null;
      throw ApiError(
        _errorMessage(status, message),
        status: status,
        uncertain: status >= 500 || status == 408 || status == 429,
      );
    }
    return data;
  }

  Future<Json> dashboard(ApiUser user) async {
    final path = switch (user.role) {
      'superAdmin' => 'super-admin',
      'admin' => 'operator-admin',
      'agent' => 'agents',
      'user' => 'clients',
      _ => throw const ApiError('Rôle non reconnu par MobiFloat.'),
    };
    return await request(
          'GET',
          '/dashboards/$path',
          query: {'recentLimit': '10'},
        )
        as Json;
  }

  Future<Json> settings(String operator) async =>
      await request('GET', '/operator-settings/$operator') as Json;

  Future<void> updateSettings(String operator, Json changes) async =>
      await request('PATCH', '/operator-settings/$operator', body: changes);

  Future<Json> receipt(String id) async =>
      await request('GET', '/operations/transactions/$id') as Json;

  Future<List<Json>> page(
    String path,
    Map<String, String> filters,
    int offset, {
    int limit = 50,
  }) async {
    final result = await request(
      'GET',
      path,
      query: {...filters, 'limit': '$limit', 'offset': '$offset'},
    );
    return (result as List).cast<Json>();
  }

  Future<List<Json>> allPages(String path, Map<String, String> filters) async {
    const limit = 100;
    final rows = <Json>[];
    while (true) {
      final next = await page(path, filters, rows.length, limit: limit);
      rows.addAll(next);
      if (next.length < limit) return rows;
    }
  }

  Future<Json?> pending(ApiUser user) async {
    final stored = await _storage.read(key: _pendingKey(user));
    return stored == null ? null : jsonDecode(stored) as Json;
  }

  String _pendingKey(ApiUser user) => 'mobifloat.pending.$_baseUrl.${user.id}';

  Future<Json> createPending(
    ApiUser user, {
    required String receiver,
    required String type,
    required num amount,
    required String currency,
    String? cashCurrency,
  }) async {
    if (await pending(user) != null) {
      throw const ApiError(
        'Une opération est déjà en attente. Rouvrez le formulaire pour la reprendre.',
      );
    }
    final draft = <String, dynamic>{
      'requestId': const Uuid().v4(),
      'sendingPersonId': user.id,
      'receivingPersonId': receiver,
      'transactionType': type,
      'transactionAmount': amount,
      'transactionCurrency': currency,
      if (cashCurrency != null && cashCurrency != currency)
        'cashCurrency': cashCurrency,
    };
    await _storage.write(key: _pendingKey(user), value: jsonEncode(draft));
    return draft;
  }

  Future<void> clearPending(ApiUser user) =>
      _storage.delete(key: _pendingKey(user));

  Future<Json> sendTransaction(Json draft, String password) async {
    final result = await request(
      'POST',
      '/operations/transactions',
      body: {...draft, 'password': password},
    );
    if (result is! Json || result['id'] is! String) {
      throw const ApiError(
        'Reçu incomplet. Réessayez avec la même opération.',
        uncertain: true,
      );
    }
    return result;
  }
}

String _errorMessage(int status, Object? message) => switch (message) {
  'Invalid credentials' => 'Identifiant ou mot de passe incorrect.',
  'Invalid transaction password' => 'Mot de passe de transaction incorrect.',
  'Insufficient funds' => 'Solde insuffisant.',
  'Balance would exceed the supported amount' =>
    'Le solde dépasserait le montant autorisé.',
  'Currency is not enabled by this operator' =>
    'Cette devise n’est pas autorisée par l’opérateur.',
  'Transaction participant not found' =>
    'Participant introuvable. Vérifiez l’UUID.',
  'Participants must have the correct roles and belong to the same operator' =>
    'Vérifiez le rôle du destinataire et son rattachement au même opérateur.',
  'The operator must configure an exchange rate before conversion' =>
    'L’administrateur doit configurer le taux de change de l’opérateur.',
  'Converted cash amount is outside the supported range' =>
    'Le montant converti est hors des limites acceptées.',
  'requestId was already used for a different transaction' =>
    'Cet identifiant appartient déjà à une autre opération. Vérifiez le reçu avant toute nouvelle saisie.',
  'Set the initial amount before making adjustments' =>
    'Le solde initial de la réserve doit être renseigné avant le réapprovisionnement.',
  'Email or phone number already in use' =>
    'Cet e-mail ou ce numéro est déjà utilisé.',
  'Phone number must match the operator specific numbers' =>
    'Le numéro doit correspondre aux préfixes de cet opérateur.',
  'Users with wallet profiles or recorded operations cannot be deleted' =>
    'Le serveur protège ce compte, car il possède un portefeuille ou des opérations enregistrées.',
  'This account has a balance, recorded operations or dependent accounts' =>
    'Ce compte est protégé car il a un solde, des opérations enregistrées ou des comptes rattachés.',
  'Agent must belong to this operator' =>
    'L’agent doit appartenir à cet opérateur.',
  _ => switch (status) {
    400 =>
      'Le serveur a refusé les données saisies. Vérifiez les champs et les montants.',
    401 => 'Authentification refusée.',
    403 => 'Ce compte n’a pas accès à cette action ou à cette ressource.',
    404 => 'Ressource introuvable. Vérifiez la référence et le préfixe /api.',
    409 => 'L’opération est en conflit avec l’état actuel du serveur.',
    _ => 'Erreur du serveur (HTTP $status).',
  },
};
