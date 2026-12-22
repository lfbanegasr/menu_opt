# MenuOpt para clientes de Android

La app llama a [la API de producción](https://menuopt-api-lfb.onrender.com/docs) con el mismo usuario cliente que la [web](https://menuopt-lfb.onrender.com/). Espera hasta 90 segundos por petición. El inicio de sesión no precarga contraseñas.

La version 1.0.2 conserva la sesion al cerrar y volver a abrir la app. El token y el perfil se guardan en almacenamiento seguro. Cerrar sesion borra esos datos. El acceso sigue sujeto al vencimiento definido por el servidor y no se guarda la contrasena.

## Prueba local

Se requiere Flutter con Dart 3.13.2 o posterior compatible, Android SDK y Java 17 o posterior compatible con Gradle. Consultá la [guía de Firebase](NOTIFICACIONES_PUSH.md) para registrar Android. El archivo de configuración de la app se guarda en `android/app/google-services.json` y se excluye de Git. La clave privada del servidor nunca va en la aplicación.

Desde la carpeta `mobile` ejecutá

```powershell
flutter pub get
flutter test
flutter build apk --release --dart-define=BASE_URL=https://menuopt-api-lfb.onrender.com
```

El APK de prueba usa la firma de depuración y se genera en `build/app/outputs/flutter-apk/app-release.apk`. Para distribuirlo en Play Store hace falta una firma propia. Sin la configuración de Firebase la aplicación permite usar el resto de sus funciones sin avisos.
