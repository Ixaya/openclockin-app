/// Configuración de compilación de la app de fichaje.
///
/// La URL del SaaS se fija al compilar:
///
///   flutter build apk --dart-define=SAAS_BASE_URL=https://fichaje.midominio.mx
///
/// Sin `--dart-define` la app arranca con [defaultSaasBaseUrl]. Es la única
/// constante que cambia entre instalaciones SaaS; las instancias propias se
/// dan de alta desde la pantalla de entrada, no recompilando.
const String defaultSaasBaseUrl = String.fromEnvironment(
  'SAAS_BASE_URL',
  defaultValue: 'https://openclock.com.mx',
);

/// Versión visible en la pantalla de entrada (soporte la pide por teléfono).
const String appVersion = '1.0.0';

/// Tope de espera de cualquier petición al servidor. Sin red, una petición sin
/// tope deja el botón de fichar colgado; con 20 s el fichaje ya está guardado en
/// la cola local y la pantalla lo dice.
const Duration requestTimeout = Duration(seconds: 20);

/// Cada cuánto se reintenta la cola mientras la app está abierta. No hay
/// escucha del sistema operativo: el reintento es un temporizador y el botón
/// «Reintentar» de la pantalla, que es lo que el trabajador puede comprobar.
const Duration syncInterval = Duration(seconds: 20);
