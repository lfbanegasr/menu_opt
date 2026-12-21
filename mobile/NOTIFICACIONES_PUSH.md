# Notificaciones push en MenuOpt

La app Android usa Firebase Cloud Messaging (FCM) para novedades y promociones de los clientes que se suscriben desde **Mi Perfil**. Las campañas generales se dirigen al tema `menuopt_promociones`. Las reservas y pedidos usan envíos privados por token de dispositivo; nunca se publican en ese tema.

## Presentación en Android

- En primer plano, FCM se muestra con `flutter_local_notifications` en el panel del sistema. El canal `menuopt_promociones_high_v2` usa importancia y prioridad altas, sonido predeterminado y vibración habilitada; el sistema y el usuario conservan el control de estas opciones.
- En segundo plano o con la app cerrada, Android presenta directamente las notificaciones FCM en el panel, usando el mismo canal predeterminado.
- Las notificaciones privadas de eventos usan el canal `menuopt_transacciones_v1`, de importancia alta.
- Al tocar una notificación de reserva o pedido se abre su detalle. La app consulta el recurso con el JWT de la sesión; FastAPI valida la titularidad o la propiedad del restaurante antes de devolver datos.
- El ID de instalación estable permite actualizar tokens FCM rotados. Al cerrar sesión, la app revoca ese dispositivo para el usuario actual e invalida el token FCM local.
- Los mensajes de primer plano no muestran además un SnackBar. Para eventos transaccionales, la app usa el `event_id` estable de la outbox para deduplicar reintentos.

## Proyecto de Firebase

La app Android y el servidor usan el proyecto personal `menuopt-lfb-personal-2026`, en el plan gratuito Spark.
El identificador de Android es `com.menuopt.menuopt_mobile` y el ID de la app de Firebase es `1:49401557930:android:fe1fa76b787f37d65df1d3`.
La cuenta de servicio `menuopt-push@menuopt-lfb-personal-2026.iam.gserviceaccount.com` tiene el rol `roles/firebasecloudmessaging.admin`.
Render guarda `FIREBASE_PROJECT_ID` y `FIREBASE_SERVICE_ACCOUNT_JSON` como variables del servicio `menuopt-api-lfb`.

La configuracion del cliente esta en `mobile/android/app/google-services.json`, excluida de Git. Para recuperarla desde la cuenta personal ejecuta

```powershell
npx -y firebase-tools@latest apps:sdkconfig ANDROID 1:49401557930:android:fe1fa76b787f37d65df1d3 --project menuopt-lfb-personal-2026 --account luisfernando.banegasro22@gmail.com --out mobile/android/app/google-services.json
```

El APK 1.0.0+9 anterior fue compilado sin Firebase y se conserva como referencia local. Instala la version 1.0.1+10 para vincularte al proyecto personal. Los avisos requieren Internet, Google Play Services y el permiso de Android. La prueba de validacion de FCM comprueba los permisos del servidor. La recepcion y apertura de los avisos se verifican por separado en un dispositivo.

## Eventos privados automatizados

FastAPI crea un registro idempotente en `notificacion_outbox` en la transacción de negocio y lo despacha como tarea en segundo plano después del commit. Las reservas nuevas conservan su estado inicial vigente `CONFIRMADA` y crean, en esa misma transacción, un evento para el restaurante y otro para el cliente. La posterior actualización de estado no vuelve a publicar esa misma confirmación.

- Cliente crea reserva válida → responsable del restaurante.
- Reserva creada correctamente en estado `CONFIRMADA` → titular de la reserva.
- Restaurante confirma una reserva que estaba pendiente → titular de la reserva (misma clave idempotente si ese evento ya existía).
- Se cancela una reserva → la otra parte (cliente o restaurante, según quién la cancele).
- Cliente registra pedido → responsable del restaurante.
- Restaurante cambia pedido a `LISTO` → titular del pedido.

Los avisos son genéricos y solo incluyen el tipo e ID del recurso. El backend no envía nombre, teléfono ni otros datos personales en el payload. Los errores de Firebase quedan con estado de envío en la outbox sin revertir reservas o pedidos.

## Configurar Firebase Admin en Render

En el servicio `menuopt-api-lfb` de Render, agrega estas variables desde **Environment** (no las guardes en el repositorio ni en `render.yaml`):

1. `FIREBASE_PROJECT_ID` = `menuopt-lfb-personal-2026`.
2. `FIREBASE_SERVICE_ACCOUNT_JSON` = contenido JSON completo de una clave de cuenta de servicio del proyecto Firebase. Pégalo como variable secreta, conservando los saltos de línea escapados del campo `private_key`.

La cuenta debe tener permiso de Firebase Cloud Messaging para enviar mensajes. Reinicia o despliega el servicio después de añadirlas; el arranque ya ejecuta `alembic upgrade head`. No se requiere ninguna clave privada en Flutter.

Los reintentos manuales de eventos `FALLIDA`, `SIN_DESTINATARIOS` o `PENDIENTE` están limitados al rol `ADMINISTRADOR` mediante `POST /notificaciones/outbox/{id_notificacion}/reintentar`. Esto permite recuperar también un evento que quedó pendiente después de una interrupción del proceso. La clave única del evento se conserva y la outbox registra los dispositivos que Firebase aceptó; un reintento parcial solo vuelve a enviar a los dispositivos fallidos. Los eventos `ENVIADA` o `ENVIANDO` no se programan de nuevo. La outbox conserva errores e intentos para diagnóstico.

## Alcance

La app Android registra dispositivos de clientes. La web de restaurantes gestiona pedidos y reservas sin solicitar permisos del navegador. La API rechaza plataformas distintas de ANDROID e ignora registros antiguos de otras plataformas durante el envío.

## Prueba en un Android con Google Play

1. Iniciá sesión en el móvil, aceptá el permiso y creá una reserva. Deberías recibir la confirmación.
2. Creá un pedido. Desde la web del restaurante avanzalo por ACEPTADO, EN_PREPARACION y LISTO. Comprobá el aviso del pedido listo en Android.
3. Probá también una cancelación desde el restaurante y verificá que el cliente reciba el aviso.
4. Al cerrar sesión comprobá que los avisos privados de la cuenta anterior no se entreguen a la siguiente.

## Activar notificaciones en un dispositivo

1. Instala la APK y abre MenuOpt.
2. Inicia sesión, entra a **Mi Perfil** y activa **Novedades y promociones**.
3. Acepta el permiso de Android 13 o posterior. La app solicita autorización y se suscribe al tema.
4. La suscripción se puede desactivar desde el mismo control.

## Probar desde Firebase Console

Con un dispositivo instalado, autorizado y suscrito:

1. En Firebase Console, abre **Messaging** y crea una campaña de notificación.
2. Elige el tema `menuopt_promociones` como destino.
3. Prueba la entrega con MenuOpt en primer plano, después en segundo plano y luego cerrada.
4. Para comprobar la navegación privada, creá una reserva desde la app y tocá la notificación de confirmación.

Android puede suprimir el aviso emergente o el sonido según los ajustes del usuario, el modo No molestar y el fabricante. La notificación permanece en el panel hasta que el usuario la descarte o la toque.

## Compilar la APK

Desde `mobile`:

```powershell
flutter build apk --release --dart-define=BASE_URL=https://menuopt-api-lfb.onrender.com
```

La versión local actual está marcada como `1.0.1+10`.
