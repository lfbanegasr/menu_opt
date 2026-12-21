# MenuOpt en Render y Neon

La [web de MenuOpt](https://menuopt-lfb.onrender.com/) usa la [API](https://menuopt-api-lfb.onrender.com/docs) y una base PostgreSQL 16 de Neon. La [prueba de conexión](https://menuopt-api-lfb.onrender.com/salud/base-datos) debe mostrar `ok` y `conectada`. Para una presentación, abrí ese enlace un minuto antes. Render puede suspender la API por inactividad.

## Recorrido de prueba

1. Usá `cliente1@menuopt.com` para consultar las planificaciones y comparar precios. En la biblioteca podés consultar las recetas y sus ingredientes. El recomendador de planes muestra restaurantes.
2. Desde el cliente elegí **DEMO | Brasas del Urubó** en Equipetrol y una mesa libre entre las 11 y las 23 para una fecha futura. Registrá una reserva y un pedido de ese mismo local.
3. En otro navegador ingresá con `restaurante@menuopt.com`. Abrí el local y avanzá el pedido por **Aceptado → En preparación → Listo → Entregado**. El aviso al cliente se genera al pasar a **Listo**.
4. Usá `tienda@menuopt.com` para administrar los lugares de compra y `admin@menuopt.com` para consultar usuarios y bitácora. También están disponibles `cliente2@menuopt.com` y `restaurante2@menuopt.com`.

Las seis contraseñas son individuales y se entregan fuera de Git. Las claves de los ejemplos de desarrollo son solo para pruebas locales. Todos los datos iniciales son ficticios.

## Mantenimiento

Los dos servicios están vinculados a `main` de `lfbanegasr/menu_opt` por separado. Comprobá la URL del remoto con `git remote -v` antes de publicar. No apliques el antiguo Blueprint de Render Postgres.

- **API** en `backend` con Docker, instancia gratuita de Virginia y comprobación de salud `/salud/base-datos`. Al iniciar ejecuta Alembic. La URL de Neon en `DATABASE_URL` lleva el esquema `postgresql+psycopg` y los parámetros de conexión segura de Neon. Usá un secreto aleatorio para `JWT_SECRET_KEY` y limitá `CORS_ORIGIN_REGEX` al dominio de la web.
- **Datos** con `MENUOPT_DEMO_HASHES` como objeto JSON que asocia los seis correos a hashes bcrypt. El seeder `python -m app.database.seed_despliegue` carga una base sin usuarios en una sola transacción. Al detectar usuarios conserva el contenido y las contraseñas. Evitá ejecutar los comandos de creación de usuarios de desarrollo contra Neon.
- **Web** en `frontend-web` con Node 22.14.0. El comando es `npm ci --include=dev && npm run build:render` y la carpeta publicada es `dist/menuopt-frontend/browser`. `API_URL` apunta a `https://menuopt-api-lfb.onrender.com`. Las rutas usan `#` para permitir recargar cualquier vista.
- **Asistente** con `AI_ENABLED=true` y `AI_PROVIDER=mock`. La demostración usa la lógica local del proyecto sin consumo de una API de modelos externa.
- **Android** usa la [configuración de notificaciones](mobile/NOTIFICACIONES_PUSH.md). La web no registra dispositivos ni pide permiso para avisos.

## Firebase Android

El proyecto personal de Firebase es `menuopt-lfb-personal-2026`. Las credenciales de envio estan configuradas en Render. La version Android con Firebase es 1.0.1+10. Ver la [guia de notificaciones](mobile/NOTIFICACIONES_PUSH.md) para probar reservas y pedidos.
