/// Guardas de configuración de Android que no se ven en un widget test.
///
/// Lo que se comprueba aquí es lo que puede romper la app en producción sin que
/// ninguna prueba de pantalla se entere: que el APK no permita HTTP claro a
/// cualquier host, y que la firma de release no caiga en la clave de depuración.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el HTTP claro sólo se permite a los hosts de desarrollo', () {
    final config = File('android/app/src/main/res/xml/network_security_config.xml');
    expect(config.existsSync(), isTrue, reason: 'falta la configuración de red');

    final xml = config.readAsStringSync();
    expect(xml, contains('<base-config cleartextTrafficPermitted="false" />'),
        reason: 'por defecto, HTTPS obligatorio');

    final permitted = RegExp(r'<domain[^>]*>([^<]+)</domain>')
        .allMatches(xml)
        .map((match) => match.group(1))
        .toSet();
    expect(permitted, {'10.0.2.2', '127.0.0.1', 'localhost'},
        reason: 'sólo el anfitrión del emulador y el propio equipo');

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:networkSecurityConfig="@xml/network_security_config"'));
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')),
        reason: 'el permiso global de HTTP claro no se usa');
  });

  test('el release no reutiliza la clave de depuración a escondidas', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('keystorePropertiesFile.exists()'));
    expect(gradle, isNot(contains('signingConfigs.getByName("debug")')));
  });
}
