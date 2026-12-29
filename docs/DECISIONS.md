# Decisiones de la v1 móvil (y por qué)

## 1. Cliente del mismo API, sin rutas nuevas para móvil

La app habla con `GET /api/estado`, `POST /entrar` y `POST /fichar`, exactamente
como la interfaz Nuxt. Nada de un `/api/v1/mobile/...` paralelo: dos contratos
para el mismo libro terminan dando dos verdades, y el día que cambie el hash
canónico habría que cambiarlo dos veces.

Consecuencias que hay que asumir y que la app resuelve:

- **No hay token de portador**: la sesión es la cookie `oci_sesion`. La app
  guarda las cookies en memoria y las reenvía, y no sigue redirecciones porque
  el `303` **es** la respuesta (`?marca=`, `?duplicada=1`, `?error=`).
- **El CSRF se pide antes de entrar** con `GET /api/estado`, que lo emite también
  sin identidad (para eso está). Tras entrar, el token rota: se vuelve a pedir.
- **La contraseña vive en el almacén seguro del teléfono** (Keystore en Android,
  Keychain en iOS) porque no hay refresh token que la sustituya. Es la misma
  contraseña personal de la web: nunca una credencial compartida por centro.

## 2. Idempotencia: el servidor manda

`POST /fichar` acepta `_idem` y ya deduplica por trabajador (`punch_idem`, 0005),
además de la ventana de 60 s por tipo. La app genera **una** clave por toque
(`m.<epochMs>.<8 bytes hex>`, dentro del alfabeto que el servidor acepta),
la guarda en la cola local **antes** de la red y la reutiliza en cada reintento.

Por qué así: el libro es append-only, una marca de más **no se puede borrar**,
sólo se puede no crear. La app no puede arreglar un duplicado; lo único que
puede hacer es no provocarlo.

## 3. Sin red: se guarda primero, se entrega después

- La cola es un JSON en `shared_preferences` (`openclockin.queue.v1`), no una
  base de datos: son decenas de entradas, no miles, y así no hay migraciones que
  mantener.
- Se entrega en **orden de captura**; si falla una por red, se corta la pasada y
  se reintenta entera después (con el temporizador de 20 s y el botón
  «Reintentar»).
- Un rechazo del servidor con motivo que no se arregla reintentando
  (`inactiva`, `tipo`) se marca como rechazado y **se queda a la vista** del
  trabajador: borrarlo sería esconder un fichaje perdido.
- `sesion`/`csrf` **no** se marcan como rechazo: se quedan pendientes y salen al
  volver a entrar.

La hora: la marca lleva la hora del servidor cuando se entrega, y la del
teléfono se queda al lado (`deviceTimeUtc`, `serverOffsetMs`) como dato
adicional. Es lo que pide el criterio de conservación. El registro alternativo con la hora
original (Disposición Séptima fr. VI) es otra pieza con su token de terminal y su
clave HMAC; meter esa clave en el teléfono de cada trabajador rompería el modelo
de amenaza de `docs/ALTERNATIVO.md`.

## 4. Doble toque: se corta en el servicio, no en el botón

`PunchService.punch` tiene un cerrojo de un solo vuelo. Un segundo toque
mientras el primero está en vuelo devuelve `busy` y **no** encola nada. Se probó
en `test/punch_service_test.dart` («el doble toque no encola ni ficha dos
veces»). El botón también se deshabilita durante el diálogo, pero la garantía no
está ahí: una pantalla mal hecha no puede romper el libro.

## 5. PIN y biometría son la llave del teléfono, no la identidad

- La identidad ante el servidor es el código y la contraseña del trabajador.
- El PIN (4 dígitos, sal + SHA-256 en el almacén seguro) y la biometría
  (`local_auth`, `MainActivity : FlutterFragmentActivity`) sólo abren la app en
  ese teléfono. No se envían al servidor y no sustituyen nada de él.

## 6. Ubicación: consentimiento explícito y nada de bloqueos

- Sin consentimiento no se pide permiso de ubicación ni se captura nada.
- Con consentimiento, la posición se captura **en el momento de fichar**, con
  tope de 6 s: sin fix no se inventa una posición.
- La geocerca de la v1 la configura el teléfono: `GET /api/estado` todavía no
  publica coordenadas del centro. Se avisa («estás fuera del área») y **no** se
  bloquea el fichaje: quien decide si una marca vale es el servidor, y hoy no
  tiene ese dato.

## 7. Dependencias: siete, todas de propósito general

`http` (Dart team), `flutter_secure_storage`, `shared_preferences`, `local_auth`,
`geolocator`, `crypto`, `intl`. Ninguna de pago, ninguna de mapas ni push. El
resto (haversine, idempotencia, cola, cerrojo de toque) está a mano porque son
treinta líneas y una dependencia más por cada una no se paga sola.
