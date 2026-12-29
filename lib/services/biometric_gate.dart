/// Desbloqueo de la app: biometría del teléfono o PIN.
///
/// No es la identificación del trabajador ante el servidor —esa es su código y
/// su contraseña, personales—, es la llave del teléfono: quien tiene el aparato
/// en la mano no ficha como el dueño sin su huella o su PIN.
library;

import 'package:local_auth/local_auth.dart';

/// Resultado de un intento de desbloqueo.
enum UnlockOutcome { success, failed, unavailable, cancelled }

abstract class BiometricGate {
  Future<bool> isAvailable();
  Future<UnlockOutcome> authenticate(String reason);
}

class DeviceBiometricGate implements BiometricGate {
  DeviceBiometricGate([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      return await _auth.canCheckBiometrics;
    } on Exception {
      return false;
    }
  }

  @override
  Future<UnlockOutcome> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok ? UnlockOutcome.success : UnlockOutcome.failed;
    } on Exception {
      return UnlockOutcome.unavailable;
    }
  }
}

/// Para pruebas y para escritorio.
class AlwaysOpenBiometricGate implements BiometricGate {
  const AlwaysOpenBiometricGate();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<UnlockOutcome> authenticate(String reason) async => UnlockOutcome.unavailable;
}
