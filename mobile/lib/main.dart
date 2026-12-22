import 'dart:async';

import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'services/auth_service.dart';
import 'core/api_client.dart';
import 'screens/home_screen.dart';
import 'services/notificaciones_push_service.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sesionRestaurada = await AuthService.instance.restaurarSesion();
  final notificaciones = NotificacionesPushService.instance;
  notificaciones.configurarNavegacion((seccion, tipoRecurso, idRecurso) {
    final navigator = notificacionesNavigatorKey.currentState;
    if (navigator == null || !ApiClient.instance.isAuthenticated) {
      notificaciones.guardarDestinoPendiente(seccion, tipoRecurso, idRecurso);
      return;
    }

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          initialSection: seccion,
          initialResourceType: tipoRecurso,
          initialResourceId: idRecurso,
        ),
      ),
      (_) => false,
    );
  });
  await notificaciones.inicializar();
  final Widget inicio = sesionRestaurada
      ? HomeScreen(
          initialSection: notificaciones.tomarSeccionPendiente() ?? 0,
          initialResourceType: notificaciones.tomarTipoRecursoPendiente(),
          initialResourceId: notificaciones.tomarIdRecursoPendiente(),
        )
      : const LoginScreen();
  runApp(MenuOptApp(inicio: inicio));
  if (sesionRestaurada) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(notificaciones.vincularDispositivoActual());
    });
  }
}

class MenuOptApp extends StatelessWidget {
  const MenuOptApp({super.key, this.inicio = const LoginScreen()});

  final Widget inicio;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MenuOpt Mobile',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      navigatorKey: notificacionesNavigatorKey,
      home: inicio,
    );
  }
}
