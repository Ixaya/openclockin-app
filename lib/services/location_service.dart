/// Posición al fichar, con consentimiento explícito.
///
/// El dato es personal, así que la app **no** pide permiso al arrancar: lo pide
/// la primera vez que se marca la casilla de conformidad, y sin conformidad no
/// se captura nada. Sin posición se ficha igual: el fichaje nunca depende del
/// GPS.
library;

import 'package:geolocator/geolocator.dart';

import 'punch_service.dart';

/// Captura de una posición puntual.
abstract class LocationProvider {
  Future<PunchLocation?> capture({Duration timeout});
}

/// Sin GPS (pruebas, o trabajador que no dio consentimiento).
class DisabledLocationProvider implements LocationProvider {
  const DisabledLocationProvider();

  @override
  Future<PunchLocation?> capture({Duration timeout = const Duration(seconds: 6)}) async => null;
}

/// Implementación con el GPS del teléfono.
class DeviceLocationProvider implements LocationProvider {
  const DeviceLocationProvider();

  @override
  Future<PunchLocation?> capture({Duration timeout = const Duration(seconds: 6)}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        ),
      );
      return PunchLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
    } on Exception {
      // Sin fix a tiempo no se inventa una posición.
      return null;
    }
  }
}
