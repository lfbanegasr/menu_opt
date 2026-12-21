import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:menuopt_mobile/core/api_client.dart';

void main() {
  test('Login usa solo el servidor configurado y envía JSON', () async {
    final transport = MockClient((request) async {
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://produccion.example/api/autenticacion/login',
      );
      expect(request.headers['Content-Type'], 'application/json');
      expect(jsonDecode(request.body), {
        'correo': 'cliente@example.com',
        'contrasena': 'clave-de-prueba',
      });
      return http.Response('{"access_token":"token-de-prueba"}', 200);
    });
    addTearDown(transport.close);
    final api = ApiClient(
      client: transport,
      baseUrl: 'https://produccion.example/api/',
    );

    final response = await api.post('/autenticacion/login', {
      'correo': 'cliente@example.com',
      'contrasena': 'clave-de-prueba',
    });
    expect(response['access_token'], 'token-de-prueba');
  });

  test('Un fallo de red no reenvía credenciales a otro servidor', () async {
    final requests = <Uri>[];
    final transport = MockClient((request) async {
      requests.add(request.url);
      throw http.ClientException('Sin conexión');
    });
    addTearDown(transport.close);
    final api = ApiClient(
      client: transport,
      baseUrl: 'https://produccion.example',
    );

    await expectLater(
      api.post('/autenticacion/login', {'contrasena': 'clave-de-prueba'}),
      throwsA(isA<ApiException>()),
    );
    expect(requests, [
      Uri.parse('https://produccion.example/autenticacion/login'),
    ]);
  });

  test(
    'Las peticiones autenticadas mantienen el token y los errores HTTP',
    () async {
      final transport = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token-de-prueba');
        return http.Response('{"detail":"Sesion expirada"}', 401);
      });
      addTearDown(transport.close);
      final api = ApiClient(client: transport);
      api.setSession(token: 'token-de-prueba', user: {});

      await expectLater(
        api.get('/usuarios/perfil'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.message, 'message', 'Sesion expirada'),
        ),
      );
    },
  );
}
