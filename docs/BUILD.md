# Compilar y firmar la app (reproducible)

Todo lo de aquí se ejecutó en este equipo para producir el APK que se instaló y se midió.
Las versiones son las que se usaron, no «la última».

## Versiones medidas

| Pieza | Versión |
|---|---|
| Flutter | 3.50.4 (stable), revision `fd84ba6db8` |
| Dart | 3.14.4 |
| JDK | Temurin 21.0.13.1+2 |
| Gradle | 9.5.0 |
| Android Gradle Plugin | 9.3.1 |
| Kotlin | 2.4.20 |
| Android SDK | platform android-36, build-tools 36.0.0 |
| App | `mx.ixaya.openclockin_mobile`, versionName 1.0.0, versionCode 1 (con splits, +ABI), minSdk 24, targetSdk 36 |

Rutas usadas aquí (cámbialas por las tuyas):

```
FLUTTER=/home/gumoz/.local/flutter-sdk/flutter/bin
JDK=/home/gumoz/.local/jdk/jdk-21.0.13.1+2/bin
ANDROID_HOME=/home/gumoz/.local/android-sdk
```

## Comandos

```sh
export PATH=$FLUTTER:$JDK:$PATH
export ANDROID_HOME=/home/gumoz/.local/android-sdk
export ANDROID_SDK_ROOT=$ANDROID_HOME
cd app

flutter --version          # 3.50.4
flutter pub get
flutter analyze            # No issues found!
flutter test               # 30 pruebas (las 4 «live» se saltan sin servidor)

flutter build apk --release --split-per-abi \
  --dart-define=SAAS_BASE_URL=https://<host-del-saas>
```

Salida (medida):

```
✓ Built build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk (21.8MB)
✓ Built build/app/outputs/flutter-apk/app-arm64-v8a-release.apk (24.0MB)
✓ Built build/app/outputs/flutter-apk/app-x86_64-release.apk (25.3MB)
```

Para medir contra una instancia levantada en el propio equipo (emulador Android,
donde `10.0.2.2` es el anfitrión):

```sh
flutter build apk --release --split-per-abi \
  --dart-define=SAAS_BASE_URL=http://10.0.2.2:8089
```

## Firma del build de pruebas internas

`android/app/build.gradle.kts` lee `android/key.properties` (fuera de git):

```
storePassword=…
keyPassword=…
keyAlias=openclockin
storeFile=../keys/openclockin-internal.jks
```

`storeFile` se resuelve **relativo al módulo `android/app/`**, por eso lleva `../`:
el almacén vive en `android/keys/`. Sin `key.properties` el release sale sin firmar
a propósito; no se reutiliza la clave de depuración.

Certificado con el que se firmó este build (verificado con `apksigner`):

```
DN: CN=OpenClockIn pruebas internas, OU=Ixaya, O=Ixaya, L=Monterrey, ST=NL, C=MX
SHA-256: ee34cd72ded665e97e21af064560ebbb2c0b3e414d78480c4949d315ef4ce744
SHA-1:   3eead0da9328c3ab6c38a7a17a5a7518ca74b6a1
```

Comprobación:

```sh
$ANDROID_HOME/build-tools/36.0.0/apksigner verify --print-certs \
  build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Es una clave **de pruebas internas**: no sirve para publicar en Play, y quien la tenga
puede firmar actualizaciones que Android aceptará sobre esta instalación. Trátala como
lo que es.

## HTTP claro: sólo para desarrollo

`android/app/src/main/res/xml/network_security_config.xml` permite HTTP **sin TLS**
únicamente hacia `10.0.2.2`, `127.0.0.1` y `localhost` (el anfitrión visto desde el
emulador). Todo lo demás sigue exigiendo HTTPS, que es como va producción. Sin ese
fichero, Android 9+ bloquea las instancias de prueba levantadas en local.

## Instalar en un dispositivo o emulador

```sh
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk   # teléfono real
adb install -r build/app/outputs/flutter-apk/app-x86_64-release.apk      # emulador x86_64
adb shell am start -n mx.ixaya.openclockin_mobile/.MainActivity
```

Por ABI: los teléfonos reales son `arm64-v8a`; `armeabi-v7a` es para equipos viejos de
32 bits; `x86_64` sólo para el emulador.
