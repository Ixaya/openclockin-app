/// Textos visibles. Español de México, con las claves en inglés: el catálogo es
/// un solo fichero para poder traducir sin tocar pantallas.
library;

abstract final class Strings {
  static const String appName = 'OpenClockIn';
  static const String signInTitle = 'Entra a fichar';
  static const String signInSubtitle = 'Usa tu código de trabajador y tu contraseña. No compartas tu cuenta.';

  static const String modeSaas = 'SaaS';
  static const String modeCustomUrl = 'URL propia';
  static const String modeSaasHelp = 'El servidor de OpenClockIn.';
  static const String modeCustomHelp = 'La dirección de la instancia de tu empresa.';

  static const String serverUrlLabel = 'Dirección del servidor';
  static const String serverUrlHint = 'fichaje.miempresa.mx';
  static const String workerCodeLabel = 'Código de trabajador';
  static const String passwordLabel = 'Contraseña';
  static const String signIn = 'Entrar';
  static const String signingIn = 'Entrando…';

  static const String homeTitle = 'Fichaje';
  static const String serverTime = 'Hora del servidor';
  static const String deviceTime = 'Hora del teléfono';
  static const String noNetworkNotice = 'Sin conexión. Los fichajes se guardan en el teléfono.';
  static const String pendingTitle = 'Guardado en el teléfono';
  static const String pendingRetry = 'Reintentar ahora';
  static const String retrying = 'Enviando…';
  static const String workday = 'Jornada de hoy';
  static const String openShift = 'Turno abierto';
  static const String noOpenShift = 'Sin turno abierto';
  static const String lastPunch = 'Último fichaje';
  static const String sealQueued = 'en cola de sello';
  static const String sealDone = 'con constancia de tiempo';
  static const String history = 'Mi historial';
  static const String historyTitle = 'Mis fichajes';
  static const String historyEmpty = 'Todavía no hay fichajes.';
  static const String privacy = 'Privacidad y bloqueo';
  static const String privacyTitle = 'Privacidad y bloqueo';
  static const String signOut = 'Cerrar sesión';
  static const String unlockTitle = 'Desbloquea la app';
  static const String unlockPinLabel = 'PIN de 4 dígitos';
  static const String unlockPin = 'Entrar con PIN';
  static const String unlockBiometrics = 'Usar huella o rostro';
  static const String wrongPin = 'PIN incorrecto.';
  static const String punchNow = 'Fichar';
  static const String recording = 'Fichando…';
  static const String confirmPunch = '¿Fichar %s ahora?';
  static const String confirm = 'Sí, fichar';
  static const String cancel = 'Cancelar';
  static const String locationConsentTitle = 'Ubicación al fichar';
  static const String locationConsentBody =
      'Si tu empresa lo exige, la app registra dónde estás al fichar. Es un dato personal: sólo se pide si lo aceptas, y puedes retirarlo cuando quieras.';
  static const String locationConsentAccept = 'Acepto registrar mi ubicación';
  static const String geofenceTitle = 'Área del centro (opcional)';
  static const String geofenceHelp =
      'Si la configuras, la app avisa cuando fichas fuera del área. La posición no se inventa: sin GPS no hay aviso.';
  static const String appLockTitle = 'Bloqueo de la app';
  static const String appLockBody = 'El PIN y la huella protegen tu cuenta en este teléfono. No sustituyen tu contraseña.';
  static const String pinSet = 'Guardar PIN';
  static const String biometrics = 'Usar huella o rostro';
  static const String saved = 'Guardado.';
  static const String saveArea = 'Guardar área';
  static const String outsideGeofence = 'Estás fuera del área del centro.';
  static const String alternative = 'capturada sin red';
  static const String correction = 'corregida';
  static const String serverDown = 'No se pudo consultar el servidor.';
  static const String recordWithoutNetwork = 'Fichar sin red';
  static const String close = 'Entendido';
}
