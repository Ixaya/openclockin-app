package mx.ixaya.openclockin_mobile

import io.flutter.embedding.android.FlutterFragmentActivity

/**
 * `FlutterFragmentActivity` y no `FlutterActivity`: la biometría del teléfono
 * (`local_auth`) necesita un FragmentActivity como host para mostrar su
 * diálogo del sistema.
 */
class MainActivity : FlutterFragmentActivity()
