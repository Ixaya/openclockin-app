/// La pantalla de entrada ofrece los dos modos y entra con el elegido.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:openclockin_mobile/app.dart';
import 'package:openclockin_mobile/data/punch_queue.dart';
import 'package:openclockin_mobile/data/session_store.dart';
import 'package:openclockin_mobile/models/server_status.dart';
import 'package:openclockin_mobile/services/session_controller.dart';

import 'support/fakes.dart';
import 'support/fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_MX');
  });

  SessionController buildController({ServerStatus? status, bool offline = false}) {
    final controller = SessionController(
      sessionStore: SessionStore(InMemorySecretStore()),
      queue: PunchQueue(InMemoryQueueStorage()),
      apiFactory: (baseUrl) => FakeApiClient(baseUrl: baseUrl, status: status, offline: offline),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets('sin sesión se ve la entrada con los dos modos', (tester) async {
    final controller = buildController();
    await controller.bootstrap();
    await tester.pumpWidget(OpenClockInApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Entra a fichar'), findsOneWidget);
    expect(find.text('SaaS'), findsOneWidget);
    expect(find.text('URL propia'), findsOneWidget);
    expect(find.byKey(const Key('saas-server')), findsOneWidget);

    await tester.tap(find.text('URL propia'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-url')), findsOneWidget);
    expect(find.byKey(const Key('saas-server')), findsNothing);
  });

  testWidgets('entrar con URL propia abre la pantalla de fichaje', (tester) async {
    final controller = buildController(status: ServerStatus.fromJson(statusJson(withShift: true)));
    await controller.bootstrap();
    await tester.pumpWidget(OpenClockInApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('URL propia'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('custom-url')), 'fichaje.miempresa.mx');
    await tester.enterText(find.byKey(const Key('worker-code')), 'EMP-001');
    await tester.enterText(find.byKey(const Key('password')), 'clave-de-prueba');
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pumpAndSettle();

    expect(controller.stage, AppStage.ready);
    expect(find.byKey(const Key('server-clock')), findsOneWidget);
    expect(find.byKey(const Key('worked-time')), findsOneWidget);
    expect(find.text('Trabajador de Prueba'), findsOneWidget);
  });

  testWidgets('una dirección que no es un servidor se rechaza con un mensaje', (tester) async {
    final controller = buildController();
    await controller.bootstrap();
    await tester.pumpWidget(OpenClockInApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('URL propia'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('custom-url')), 'file:///etc/passwd');
    await tester.enterText(find.byKey(const Key('worker-code')), 'EMP-001');
    await tester.enterText(find.byKey(const Key('password')), 'x');
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pumpAndSettle();

    expect(controller.stage, AppStage.signedOut);
    expect(find.byKey(const Key('login-error')), findsOneWidget);
  });

  testWidgets('sin red se abre el fichaje y se avisa de la cola', (tester) async {
    final controller = buildController(offline: true);
    await controller.bootstrap();
    await tester.pumpWidget(OpenClockInApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('worker-code')), 'EMP-001');
    await tester.enterText(find.byKey(const Key('password')), 'clave-de-prueba');
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pumpAndSettle();

    expect(controller.stage, AppStage.signedOut);
    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.textContaining('No se pudo llegar'), findsOneWidget);
  });
}
