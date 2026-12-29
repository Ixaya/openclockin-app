/// Fallos que la app sabe distinguir, con el código del servidor cuando lo hay.
///
/// El servidor contesta con `?error=<código>` (docs/HTTP-API.md §Errores). Aquí
/// el código se conserva tal cual —sirve para la prueba y para el informe— y se
/// traduce a una frase para la pantalla en [serverErrorText].
library;

/// El servidor respondió algo que no es lo esperado.
class ApiFailure implements Exception {
  ApiFailure(this.code, {this.detail});

  /// Código del servidor (`csrf`, `credenciales`, `inactiva`, `tipo`…) o uno
  /// propio de la app (`respuesta`, `url`, `desconocido`).
  final String code;

  /// Detalle libre para el registro; nunca se pinta sin escapar.
  final String? detail;

  @override
  String toString() => 'ApiFailure($code${detail == null ? '' : ': $detail'})';
}

/// No hubo respuesta: sin red, DNS, TLS o tiempo agotado. Lo que se envió no
/// llegó a escribirse en el libro, así que se reintenta con la misma clave.
class NetworkFailure implements Exception {
  NetworkFailure(this.detail);

  final String detail;

  @override
  String toString() => 'NetworkFailure($detail)';
}

/// La contraseña o el código de trabajador no son válidos.
class LoginFailure implements Exception {
  LoginFailure(this.code);

  final String code;

  @override
  String toString() => 'LoginFailure($code)';
}

/// Frases de la pantalla para los códigos del servidor. Español de México; los
/// identificadores del código van en inglés.
String serverErrorText(String code) {
  switch (code) {
    case 'credenciales':
      return 'El código o la contraseña no son correctos.';
    case 'bloqueo':
      return 'Demasiados intentos. Espera unos minutos y vuelve a intentar.';
    case 'inactiva':
      return 'Tu cuenta o tu centro están dados de baja. Habla con administración.';
    case 'sesion':
      return 'Tu sesión terminó. Vuelve a entrar.';
    case 'csrf':
      return 'La sesión caducó. Vuelve a entrar.';
    case 'sinpersona':
      return 'Esta cuenta no tiene una persona a la que apuntar fichajes.';
    case 'tipo':
      return 'El servidor no reconoce ese tipo de fichaje.';
    case 'centro':
      return 'Hay más de un centro activo y no se indicó cuál.';
    case 'idem':
      return 'El identificador del fichaje no es válido.';
    case 'datos':
      return 'Faltan datos para completar la operación.';
    case 'url':
      return 'La dirección del servidor no es válida.';
    case 'respuesta':
      return 'El servidor contestó algo que la app no entiende.';
    default:
      return 'No se pudo completar la operación ($code).';
  }
}
