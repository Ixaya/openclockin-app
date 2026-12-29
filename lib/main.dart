/// Arranque: monta el almacenamiento real (Keystore y preferencias) y abre la
/// sesión guardada, si la hay.
library;

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/prefs_queue_storage.dart';
import 'data/punch_queue.dart';
import 'data/session_store.dart';
import 'services/biometric_gate.dart';
import 'services/location_service.dart';
import 'services/session_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX');

  final controller = SessionController(
    sessionStore: SessionStore(DeviceSecretStore()),
    queue: PunchQueue(await PrefsQueueStorage.open()),
    locationProvider: const DeviceLocationProvider(),
    biometricGate: DeviceBiometricGate(),
  );

  await controller.bootstrap();

  runApp(OpenClockInApp(controller: controller));
}
