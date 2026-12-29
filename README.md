# OpenClockIn — app de fichaje (Flutter)

App móvil de fichaje para Android e iOS. **No sustituye la web**: el fichaje por
navegador sigue siendo el camino de cero instalación. Esta app es para quien
ficha a diario desde el teléfono, muchas veces sin buena señal.

Repositorio: <https://github.com/Ixaya/openclockin-app>. Licencia **AGPL-3.0**,
la misma del producto ([`LICENSE`](LICENSE)); el producto del que es cliente
está en <https://github.com/Ixaya/openclockin>.

Es un cliente del API del producto: las rutas, el CSRF, la cookie de sesión y la
idempotencia son las mismas que usa la interfaz Nuxt (`docs/HTTP-API.md` y
`web/docs/API-CONTRACT.md` del repositorio `Ixaya/openclockin`). No hay rutas
nuevas para móvil.

## Qué hace la v1

| Pieza | Dónde |
|---|---|
| Entrada con **dos modos**: SaaS o URL propia de la instancia | `lib/ui/login_page.dart` |
| Fichar con la acción que propone el servidor, en dos toques | `lib/ui/home_page.dart` |
| Cola local **sin perder ni duplicar** | `lib/services/punch_service.dart`, `lib/data/punch_queue.dart` |
| Hora del servidor como referencia; la del teléfono es un dato adicional | `lib/data/api_client.dart` (`X-Hora-Del-Servidor`) |
| PIN de 4 dígitos o biometría para abrir la app | `lib/services/biometric_gate.dart` |
| Historial del trabajador (mismas marcas que la web) | `lib/ui/history_page.dart` |
| Ubicación con consentimiento y aviso de geocerca | `lib/ui/privacy_page.dart`, `lib/services/location_service.dart` |

## Compilar el APK de pruebas internas

Versión medida y con la que se generó el APK de pruebas internas:

```
Flutter 3.50.4 (stable) · Dart 3.14.4
JDK 21 (Temurin 21.0.13.1+2)
Android SDK: platform android-36, build-tools 36.0.0, platform-tools
Gradle 9.5.0 · AGP 9.3.1
```

```sh
flutter pub get

# Firma (una sola vez): crea android/keys/…jks y android/key.properties
# con storePassword, keyPassword, keyAlias y storeFile. Los dos ficheros están
# en .gitignore: no se versionan. `storeFile` se resuelve desde android/app/,
# así que se escribe ../keys/openclockin-internal.jks.

flutter build apk --release --split-per-abi \
  --dart-define=SAAS_BASE_URL=https://<host-del-saas>
```

Los detalles completos —versiones, huella del certificado, el `network_security_config`
que abre HTTP claro sólo a `10.0.2.2`/`localhost` para medir— están en
[`docs/BUILD.md`](docs/BUILD.md). La medición en un Android (emulador 15) con capturas
está en [`docs/EVIDENCIA.md`](docs/EVIDENCIA.md).

`SAAS_BASE_URL` es el servidor del modo **SaaS**. Sin ese `--dart-define` la app
usa el valor por defecto de `lib/core/config.dart`. Las instancias propias **no**
necesitan recompilar: se dan de alta desde la pantalla de entrada con «URL
propia».

Sin `android/key.properties` el build de release sale **sin firmar** a
propósito: no se reutiliza la clave de depuración a escondidas.

## Pruebas

```sh
flutter analyze                  # 0 issues
flutter test                     # 30 pruebas: contrato, cola, doble toque, geocerca, pantallas y configuración de Android
```

Y contra el producto de verdad (PHP + PostgreSQL levantados aparte):

```sh
OPENCLOCKIN_TEST_URL=http://127.0.0.1:8089 \
OPENCLOCKIN_TEST_CODE=EMP-001 \
OPENCLOCKIN_TEST_PASSWORD=<clave de prueba> \
flutter test test/live/local_server_test.dart
```

Esa tanda entra por el formulario real, ficha, y comprueba en el libro que el
modo avión deja **una sola** marca.

## Cómo se garantiza «sin perder ni duplicar»

1. La clave de idempotencia (`_idem`) se genera **una vez** por toque y no
   cambia nunca.
2. La entrada se escribe en la cola local **antes** de intentar la red.
3. Al volver la conexión se entrega en orden con la misma clave: el servidor
   contesta `duplicada=1` en vez de crear otra marca (`punch_idem`, 0005).
4. El doble toque se corta en el servicio (`PunchService.punch`): mientras hay
   un fichaje en vuelo, el segundo toque devuelve `busy` y no encola nada.

El libro es append-only: una marca de más no se puede borrar, sólo no crear. Por
eso la idempotencia es del servidor y la app sólo la respeta.

## Límites conocidos (dichos, no escondidos)

- **La geocerca no la publica el servidor todavía**: `GET /api/estado` no trae el
  centro con coordenadas. La v1 la configura el teléfono (pantalla de
  privacidad) y avisa; no bloquea el fichaje. Cuando el contrato traiga la
  geocerca del centro, el sitio donde entra es `GeofenceConfig`.
- **La hora de un fichaje capturado sin red es la del servidor en el momento de
  entregarlo**, y la del teléfono se guarda al lado como dato adicional, que es
  lo que pide el criterio de conservación. El registro alternativo con la hora original
  (`POST /api/alternativos`, Disposición Séptima fr. VI) es otra pieza, con su
  propio token de terminal, y no se usa aquí.
- **No hay notificaciones push** ni mapas: nada de terceros de pago.
- La app no implementa nómina ni reportes: eso vive en la web.

## Licencia

GNU Affero General Public License v3.0 — ver [`LICENSE`](LICENSE). Es la misma
licencia del producto `Ixaya/openclockin`: si distribuyes o sirves esta app como
parte de un servicio, la fuente correspondiente tiene que ir contigo.
