# Integración del checador en reloj_checador_gena

Todo mi código vive en carpetas nuevas. De tus archivos solo toqué 7 y están listados abajo.

## Cómo se conecta

- Tu acceso (registro, roles, logo) sigue igual. Al iniciar sesión, `lib/main.dart` abre
  `PantallaPrincipal` (`lib/checador/pantalla_principal.dart`):
  - rol **Operador**: flujo del chofer (`lib/checador/chofer.dart`).
  - rol **Supervisor**: monitor del administrador (`lib/checador/monitor.dart`).
- Para probar: Operador `chofer1@gena.com` / `123`, Supervisor `admin@gena.com` / `123`.

## Archivos nuevos

- `lib/checador/`: chofer, pantalla_principal, monitor, geocercas, admin_mapa, admin_geocercas,
  admin_rutas, admin_solicitudes, admin_reportes, admin_reporte_horarios.
- `supabase/schema.sql`: tablas, permisos y funciones del servidor (Postgres / Supabase).
- `prototipos/`: los dos prototipos HTML, solo de referencia.

## Archivos tuyos que modifiqué (7)

| Archivo | Cambio |
|---|---|
| `lib/main.dart` | Quité lo duplicado (ver abajo), quité 2 imports que ya no se usan y reemplacé `ChecadorHomePage(...)` por `PantallaPrincipal(...)`. `AuthScreen`, `UsuarioApp` y el tema quedan igual. |
| `pubspec.yaml` | Agregué `permission_handler`, `flutter_map`, `latlong2`, `pdf` y `printing`. Tus paquetes y versiones no cambian. |
| `android/.../AndroidManifest.xml` | Permisos `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION` y `POST_NOTIFICATIONS`. |
| `ios/Runner/Info.plist` | `NSFaceIDUsageDescription`, `NSLocationWhenInUseUsageDescription` y `UIBackgroundModes: location`. |
| `macos/Runner/DebugProfile.entitlements` | `network.client` y `files.user-selected.read-write`. |
| `macos/Runner/Release.entitlements` | Lo mismo. |

## Lo tuyo que se reemplazó por lo mío (eran lo mismo)

- `ChecadorHomePage` (ENTRADA, PARADA y SALIDA con placa y modelo) → panel del chofer con Entrada,
  Parada, Destino, Regreso de viaje y Salida.
- `RegistroEvento` y `obtenerUbicacionActual()` → la lógica de checadas y ubicación de `chofer.dart`.
- El historial de sesión → la lista de checadas del panel.

## Lo tuyo que se conservó

- Pantalla de acceso con registro y roles, el logo y el color verde. Mi pantalla de acceso era
  solo un marcador de posición, sin registro ni roles, y por eso no la usé. Si prefieres la mía,
  se cambia.
- `Matrícula / Placa`: tu app la pedía y la mía no. La agregué a los datos del chofer, al perfil
  y al esquema SQL para no perder ese dato.

## Ajustes por tu versión de paquetes

- `local_auth` 3.x: adapté la llamada de biometría (`biometricOnly: true`, sin `AuthenticationOptions`).

## Cosas que conviene saber

- Tu `Info.plist` no tenía los textos de Face ID ni de ubicación; sin ellos esas funciones fallan en
  iPhone. Ya quedaron agregados.
- Tu acceso guarda usuarios y contraseñas en memoria. Mi opción «Cambiar usuario o contraseña» del
  perfil no actualiza esa lista; se unirá cuando conectes el servidor.
- `test/widget_test.dart` ya estaba roto antes (es la prueba del contador y usa un paquete que no
  está en el proyecto). No lo toqué.
- `pubspec.lock` quedó desactualizado: `flutter pub get` lo regenera.
- Antes de publicar, quita las credenciales de prueba que se muestran en la pantalla de acceso.
- Nada se ha compilado ni probado en un dispositivo.

## Diseño adaptable (responsive)

Cambios solo dentro de `lib/checador/` (no se tocó ningún archivo tuyo). Archivo nuevo: `responsive.dart`.

| Pantalla | Ancho menor a 600 (celular) | 600 a 999 (tableta, laptop pequeña) | 1000 o más (monitor) |
|---|---|---|---|
| Chofer: datos | Una columna, ancho máximo de 560 | Igual | Igual, centrada |
| Chofer: panel | Una columna con desplazamiento; botones más delgados si la pantalla es baja | Con 720 o más: botones a la izquierda e historial a la derecha | Igual |
| Monitor: menú | Barra superior y menú deslizable | Menú lateral compacto | Menú lateral extendido |
| Geocercas y rutas | Mapa arriba y lista abajo | Con 720 o más: mapa y lista lado a lado | Igual |
| Reporte de paradas | Mapa arriba y lista abajo (menos de 720) | Lado a lado | Igual |
| Solicitudes | Tarjetas con botones que bajan de renglón si no caben | Igual | Centradas, ancho máximo de 900 |

- Los formularios y las listas se desplazan, así que no se desbordan en pantallas bajas, en horizontal
  ni con letra grande del sistema.
- Los diálogos también se desplazan (`scrollable: true`).
- El selector de capas del mapa se reduce si el mapa es angosto.
- No se probó en dispositivos reales. Conviene revisar con el simulador de Flutter DevTools
  (Device Preview) un celular pequeño (320 px de ancho), uno grande, una tableta y ventanas de
  1280x720 y 1920x1080.
