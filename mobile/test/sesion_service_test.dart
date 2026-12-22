import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:menuopt_mobile/core/api_client.dart';
import 'package:menuopt_mobile/services/sesion_service.dart';

class AlmacenMemoria implements AlmacenSesion {
  String? valor;

  @override
  Future<String?> leer() async => valor;

  @override
  Future<void> guardar(String contenido) async => valor = contenido;

  @override
  Future<void> borrar() async => valor = null;
}

String tokenConVencimiento(int segundos) {
  final expira = DateTime.now().millisecondsSinceEpoch ~/ 1000 + segundos;
  final payload = base64Url.encode(utf8.encode(jsonEncode({'exp': expira})));
  return 'cabecera.$payload.firma-de-prueba';
}

void main() {
  const usuario = {
    'id_usuario': 2,
    'nombres': 'Cliente',
    'rol': {'nombre': 'CLIENTE'},
  };
  late AlmacenMemoria almacen;

  setUp(() => almacen = AlmacenMemoria());

  test('Cerrar y recrear el cliente restaura el token y el usuario', () async {
    final primero = ApiClient(baseUrl: 'https://api.example');
    final token = tokenConVencimiento(3600);
    await SesionService(api: primero, almacen: almacen).guardar(token, usuario);

    final segundo = ApiClient(baseUrl: 'https://api.example');
    expect(segundo.isAuthenticated, isFalse);
    expect(
      await SesionService(api: segundo, almacen: almacen).restaurar(),
      isTrue,
    );
    expect(segundo.token, token);
    expect(segundo.currentUser, usuario);
    expect(segundo.userRole, 'CLIENTE');
  });

  test('Cerrar sesion borra el acceso persistido y el de memoria', () async {
    final api = ApiClient();
    final sesion = SesionService(api: api, almacen: almacen);
    await sesion.guardar(tokenConVencimiento(3600), usuario);
    await sesion.borrar();
    expect(api.isAuthenticated, isFalse);
    expect(almacen.valor, isNull);
    expect(await sesion.restaurar(), isFalse);
  });

  test('Una sesion vencida se descarta al iniciar', () async {
    final api = ApiClient();
    final sesion = SesionService(api: api, almacen: almacen);
    await sesion.guardar(tokenConVencimiento(-60), usuario);
    expect(await sesion.restaurar(), isFalse);
    expect(api.isAuthenticated, isFalse);
    expect(almacen.valor, isNull);
  });

  test('La sesion de otro servidor no se reutiliza', () async {
    await SesionService(
      api: ApiClient(baseUrl: 'https://anterior.example'),
      almacen: almacen,
    ).guardar(tokenConVencimiento(3600), usuario);
    final nuevo = ApiClient(baseUrl: 'https://nuevo.example');
    expect(
      await SesionService(api: nuevo, almacen: almacen).restaurar(),
      isFalse,
    );
    expect(nuevo.isAuthenticated, isFalse);
    expect(almacen.valor, isNull);
  });

  test('Un rol web guardado no inicia la aplicacion cliente', () async {
    final api = ApiClient();
    final sesion = SesionService(api: api, almacen: almacen);
    await sesion.guardar(tokenConVencimiento(3600), {
      'rol': {'nombre': 'ADMINISTRADOR'},
    });
    expect(await sesion.restaurar(), isFalse);
    expect(api.isAuthenticated, isFalse);
  });

  test('Datos corruptos abren el ingreso sin fallar', () async {
    almacen.valor = '{incompleto';
    final api = ApiClient();
    expect(
      await SesionService(api: api, almacen: almacen).restaurar(),
      isFalse,
    );
    expect(almacen.valor, isNull);
    expect(api.isAuthenticated, isFalse);
  });

  test('JWT sin vencimiento no restaura la sesion', () async {
    final api = ApiClient();
    final sesion = SesionService(api: api, almacen: almacen);
    final payload = base64Url.encode(utf8.encode('{}'));
    await sesion.guardar('cabecera.$payload.firma-de-prueba', usuario);
    expect(await sesion.restaurar(), isFalse);
    expect(api.isAuthenticated, isFalse);
  });
}
