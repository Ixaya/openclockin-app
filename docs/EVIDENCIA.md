# Medición de la v1 móvil — qué se ejecutó y qué salió

Fecha: 29 de diciembre de 2026. Todo lo de aquí salió de comandos ejecutados en un
equipo de Ixaya; las capturas están en [`medicion/`](medicion/) y las que se
citan por nombre (`01-login-saas.png`, …) son esas.

## Montaje

| Pieza | Qué fue |
|---|---|
| Producto | `Ixaya/openclockin` (PHP 8.5.8 + PostgreSQL 18.7), servido con `php -S 127.0.0.1:8089 -t public public/index.php` |
| Base | `oc_mobile`, migraciones 0001–0009 aplicadas (`bin/migrate status`) |
| Datos | trabajador ficticio `EMP-001` «Ana María Pérez», centro «Planta Monterrey»; ninguna persona real |
| Dispositivo | **emulador** Android 15 (`x86_64`, AVD `fichaje`), APK `app-x86_64-release.apk`. **No** un teléfono físico: eso queda pendiente |
| App | `--dart-define=SAAS_BASE_URL=http://10.0.2.2:8089` (el anfitrión visto desde el emulador) |

## Suites

```
flutter analyze                 → No issues found! (ran in 4.2s)
flutter test                    → +30 ~4 (las 4 «live» se saltan sin servidor)
flutter test test/live/local_server_test.dart   (con el producto levantado)
                                → +4: entrada, credenciales malas, fichar en línea,
                                  modo avión con una sola marca
```

## 1. Entrada con los dos modos

Capturas `01-login-saas.png` y `02-login-url-propia.png`: la pestaña **SaaS** enseña el
servidor del producto y la pestaña **URL propia** pide «Dirección del servidor»
(funcionan las dos, `03-login-lleno.png` con `EMP-001`).

## 2. Fichar y sello del servidor

`04-fichaje.png`: «Hora del servidor 06:44:48» junto a la del teléfono, la persona, el
centro, el turno y la acción que propone el servidor («Fichar entrada»).
`05-confirmacion.png`: diálogo «¿Sí, fichar?».
`06-fichaje-hecho.png`: «Fichaje registrado con la hora del servidor».

En el libro queda la marca con su hash y su trabajo de sellado:

```
 kind | origin |          occurred_at          |   record_hash
------+--------+-------------------------------+------------------
 out  | web    | 2026-12-29 06:46:09.027286-06 | 81a7ea1621479943
 in   | web    | 2026-12-29 06:45:15.513981-06 | 9c983f3c6ff9aed5
```

`10-panel-web.png` es el panel web (`/panel`, sesión de `EMP-001`) con esas dos marcas:
**el sello lo pone el servidor**, la app sólo manda la petición. Con este producto y
sin un PSC contratado el estado es «en cola de sellado» (`seal_job.state = pending`,
8 de 8): no se emite constancia de tiempo, y la app no la inventa.

## 3. Doble toque

Dos toques seguidos sobre «Sí, fichar»: el libro pasó de **6 a 7** marcas, una sola
nueva (entrada de 06:45:15). La garantía está en el servicio (`PunchService.punch`,
cerrojo de un solo vuelo) y en el `_idem` que no cambia; también hay prueba unitaria.

## 4. Modo avión

1. `adb shell cmd connectivity airplane-mode enable` → `ping 10.0.2.2` = «Network is unreachable».
2. Fichar salida. `07-modo-avion.png`: «1 fichaje guardado en el teléfono… la hora que
   cuenta la pone el servidor». El servidor seguía con **7** marcas.
3. `adb shell cmd connectivity airplane-mode disable`, espera del reintento.
   `08-sincronizado.png`: sin aviso de cola, último fichaje **salida · 06:46:09**.
   El libro pasó de **7 a 8** marcas: una sola, con hora del servidor (el teléfono
   marcaba 06:45:35 y quedó registrado lo que dijo el servidor al entregar).

Estado final del libro: `marcas = 8`, `claves de idempotencia = 8` (una por marca, sin
duplicados), `seal_job = 8 pending`.

## 5. Historial del trabajador

`09-historial.png`: «Mis fichajes» con las 8 marcas, su hora, si es entrada o salida,
el origen (`web`, que es lo que el servidor registra para el API) y el estado de
sellado — la misma información que el panel web.

## Lo que NO está medido (dicho, no escondido)

- **Teléfono físico**: la medición se hizo en emulador Android 15. Instalar y capturar
  en un Android real sigue pendiente; el APK `arm64-v8a` está compilado y firmado.
- **Sello NOM-151 real**: no hay PSC contratado en esta instancia, así que las marcas
  quedan «en cola de sellado». Lo que se midió es que el sello lo encola el servidor.
- **Biometría y PIN**: implementados (`lib/ui/lock_page.dart`, `local_auth`), con
  pruebas de widget, pero no hay huella en el emulador: no se capturó su uso real.
- **Geocerca**: el teléfono configura el centro y avisa; el servidor todavía no publica
  coordenadas del centro en `GET /api/estado`, así que el aviso no bloquea el fichaje.
