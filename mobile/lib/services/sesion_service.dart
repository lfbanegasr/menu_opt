import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';

abstract class AlmacenSesion {
  Future<String?> leer();
  Future<void> guardar(String valor);
  Future<void> borrar();
}

class AlmacenSesionSeguro implements AlmacenSesion {
  static const _clave = 'menuopt_sesion';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<String?> leer() => _storage.read(key: _clave);

  @override
  Future<void> guardar(String valor) =>
      _storage.write(key: _clave, value: valor);

  @override
  Future<void> borrar() => _storage.delete(key: _clave);
}

class SesionService {
  SesionService({required ApiClient api, AlmacenSesion? almacen})
    : _api = api,
      _almacen = almacen ?? AlmacenSesionSeguro();

  final ApiClient _api;
  final AlmacenSesion _almacen;

  Future<void> guardar(String token, Map<String, dynamic> usuario) async {
    await _almacen.guardar(
      jsonEncode({
        'servidor': _api.baseUrl,
        'token': token,
        'usuario': usuario,
      }),
    );
    _api.setSession(token: token, user: usuario);
  }

  Future<bool> restaurar() async {
    _api.clearSession();
    try {
      final contenido = await _almacen.leer();
      if (contenido == null) return false;
      final datos = jsonDecode(contenido) as Map<String, dynamic>;
      final token = datos['token'] as String;
      final usuario = Map<String, dynamic>.from(datos['usuario'] as Map);
      final partes = token.split('.');
      if (partes.length != 3) throw const FormatException('Sesion invalida');
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
      ) as Map<String, dynamic>;
      final expira = claims['exp'];
      if (datos['servidor'] != _api.baseUrl ||
          usuario['rol']?['nombre']?.toString().trim().toUpperCase() !=
              'CLIENTE' ||
          expira is! num ||
          expira <= DateTime.now().millisecondsSinceEpoch ~/ 1000) {
        await _almacen.borrar();
        return false;
      }
      // La API sigue verificando la firma y los permisos de cada peticion.
      _api.setSession(token: token, user: usuario);
      return true;
    } catch (_) {
      try {
        await _almacen.borrar();
      } catch (_) {
        // Un fallo de almacenamiento no impide abrir la pantalla de ingreso.
      }
      return false;
    }
  }

  Future<void> borrar() async {
    _api.clearSession();
    await _almacen.borrar();
  }
}
