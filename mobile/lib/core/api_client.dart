import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient {
  static final ApiClient instance = ApiClient();

  static const bool _isRelease = bool.fromEnvironment('dart.vm.product');
  static const String _productionBaseUrl = 'https://menuopt-api-lfb.onrender.com';
  static const String configuredBaseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: _productionBaseUrl,
  );
  static const List<String> _localBaseUrls = [
    'http://192.168.0.4:8000', // API local en la red de desarrollo.
    'http://10.0.2.2:8000', // Emulador Android.
    'http://localhost:8000', // Web / Windows desktop.
    'http://127.0.0.1:8000',
  ];

  /// Construye candidatos verificables sin permitir hosts locales en release.
  static List<String> buildCandidateUrls({
    required bool release,
    required String configuredBaseUrl,
  }) {
    if (release) {
      final uri = Uri.tryParse(configuredBaseUrl);
      final productionUrl =
          uri?.scheme == 'https' && uri?.host.isNotEmpty == true
          ? configuredBaseUrl
          : _productionBaseUrl;
      return [productionUrl];
    }

    return [
      if (configuredBaseUrl.isNotEmpty) configuredBaseUrl,
      ..._localBaseUrls,
    ];
  }

  // Render puede necesitar tiempo para despertar; la IA tiene hasta 60 segundos.
  static const requestTimeout = Duration(seconds: 90);

  // Elegir un solo destino para no reenviar credenciales si falla la conexión.
  ApiClient({http.Client? client, String baseUrl = configuredBaseUrl})
    : _client = client ?? http.Client(),
      baseUrl = buildCandidateUrls(
        release: _isRelease,
        configuredBaseUrl: baseUrl,
      ).first;

  final http.Client _client;
  final String baseUrl;

  String? token;
  Map<String, dynamic>? currentUser;

  bool get isAuthenticated => token != null && token!.isNotEmpty;
  String get userRole => currentUser?['rol']?['nombre'] ?? '';
  String get userName {
    final n = currentUser?['nombres'] ?? '';
    final a = currentUser?['apellidos'] ?? '';
    final full = '$n $a'.trim();
    return full.isNotEmpty ? full : (currentUser?['correo'] ?? 'Usuario');
  }

  String get userEmail => currentUser?['correo'] ?? '';

  void setSession({required String token, required Map<String, dynamic> user}) {
    this.token = token;
    currentUser = user;
  }

  void clearSession() {
    token = null;
    currentUser = null;
  }

  Map<String, String> _headers([Map<String, String>? extra]) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    if (extra != null) {
      map.addAll(extra);
    }
    return map;
  }

  Uri _resolveUri(String base, String path) {
    final cleanBase = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$cleanBase$cleanPath');
  }

  Future<dynamic> get(String path) async {
    try {
      final res = await _client
          .get(_resolveUri(baseUrl, path), headers: _headers())
          .timeout(requestTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw _connectionError(e);
    }
  }

  Future<dynamic> post(String path, [dynamic body]) async {
    try {
      final res = await _client
          .post(
            _resolveUri(baseUrl, path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(requestTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw _connectionError(e);
    }
  }

  Future<dynamic> put(String path, [dynamic body]) async {
    try {
      final res = await _client
          .put(
            _resolveUri(baseUrl, path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(requestTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw _connectionError(e);
    }
  }

  Future<dynamic> patch(String path, [dynamic body]) async {
    try {
      final res = await _client
          .patch(
            _resolveUri(baseUrl, path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(requestTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw _connectionError(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final res = await _client
          .delete(_resolveUri(baseUrl, path), headers: _headers())
          .timeout(requestTimeout);
      return _handleResponse(res);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw _connectionError(e);
    }
  }

  ApiException _connectionError(Object error) {
    if (error is TimeoutException) {
      return ApiException(
        'El servidor está tardando en responder. Intenta nuevamente en un momento.',
      );
    }
    return ApiException(
      'No se pudo conectar con MenuOpt. Revisa tu conexión a Internet e intenta nuevamente.',
    );
  }

  dynamic _handleResponse(http.Response res) {
    if (res.statusCode == 204) {
      return null;
    }
    dynamic decoded;
    try {
      decoded = res.body.isNotEmpty
          ? jsonDecode(utf8.decode(res.bodyBytes))
          : null;
    } catch (_) {
      decoded = res.body;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }

    String errorMsg = 'Error en el servidor (${res.statusCode})';
    if (decoded is Map<String, dynamic>) {
      if (decoded['detail'] != null) {
        if (decoded['detail'] is List) {
          final errs = (decoded['detail'] as List)
              .map((e) {
                if (e is Map && e['msg'] != null) {
                  final loc = e['loc'] is List
                      ? (e['loc'] as List)
                            .where((p) => p != 'query' && p != 'body')
                            .join('.')
                      : '';
                  return loc.isNotEmpty ? '$loc: ${e['msg']}' : '${e['msg']}';
                }
                return e.toString();
              })
              .join('\n');
          errorMsg = errs.isNotEmpty ? errs : decoded['detail'].toString();
        } else {
          errorMsg = decoded['detail'].toString();
        }
      } else if (decoded['message'] != null) {
        errorMsg = decoded['message'].toString();
      }
    }
    throw ApiException(errorMsg, res.statusCode);
  }
}
