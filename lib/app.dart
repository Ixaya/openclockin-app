/// Raíz de la app: elige la pantalla según el estado de la sesión.
library;

import 'package:material_ui/material_ui.dart';

import 'services/session_controller.dart';
import 'ui/home_page.dart';
import 'ui/lock_page.dart';
import 'ui/login_page.dart';
import 'ui/strings.dart';
import 'ui/theme.dart';

class OpenClockInApp extends StatelessWidget {
  const OpenClockInApp({super.key, required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX'), Locale('en', 'US')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          switch (controller.stage) {
            case AppStage.loading:
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            case AppStage.signedOut:
              return LoginPage(controller: controller);
            case AppStage.locked:
              return LockPage(controller: controller);
            case AppStage.ready:
              return HomePage(controller: controller);
          }
        },
      ),
    );
  }
}
