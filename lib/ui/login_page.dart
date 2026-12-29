/// Pantalla de entrada con los dos modos: **SaaS** o **URL propia**.
///
/// El modo no es decoración: decide a qué servidor se le pide el CSRF, dónde se
/// abre la sesión y qué dirección queda guardada en el teléfono.
library;

import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../services/session_controller.dart';
import 'strings.dart';
import 'theme.dart';

enum LoginMode { saas, customUrl }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.controller});

  final SessionController controller;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _url = TextEditingController();
  LoginMode _mode = LoginMode.saas;
  bool _submitting = false;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _url.dispose();
    super.dispose();
  }

  String get _baseUrlInput => _mode == LoginMode.saas ? defaultSaasBaseUrl : _url.text;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    await widget.controller.signIn(
      baseUrlInput: _baseUrlInput,
      workerCode: _code.text,
      password: _password.text,
    );
    if (mounted) {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.controller.error;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    Strings.appName,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(Strings.signInTitle, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    Strings.signInSubtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Brand.muted),
                  ),
                  const SizedBox(height: 24),

                  // Los dos modos, elegidos aquí mismo.
                  SegmentedButton<LoginMode>(
                    key: const Key('login-mode'),
                    segments: const [
                      ButtonSegment(
                        value: LoginMode.saas,
                        label: Text(Strings.modeSaas),
                        icon: Icon(Icons.cloud_outlined),
                      ),
                      ButtonSegment(
                        value: LoginMode.customUrl,
                        label: Text(Strings.modeCustomUrl),
                        icon: Icon(Icons.dns_outlined),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (selection) => setState(() => _mode = selection.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _mode == LoginMode.saas ? Strings.modeSaasHelp : Strings.modeCustomHelp,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Brand.muted),
                  ),
                  const SizedBox(height: 16),

                  if (_mode == LoginMode.saas)
                    Container(
                      key: const Key('saas-server'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      decoration: BoxDecoration(
                        color: Brand.ivory,
                        border: Border.all(color: Brand.rule),
                        borderRadius: BorderRadius.circular(Brand.radius),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_outline, size: 18, color: Brand.muted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              Uri.tryParse(defaultSaasBaseUrl)?.host ?? defaultSaasBaseUrl,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    TextField(
                      key: const Key('custom-url'),
                      controller: _url,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: Strings.serverUrlLabel,
                        hintText: Strings.serverUrlHint,
                      ),
                    ),
                  const SizedBox(height: 16),

                  TextField(
                    key: const Key('worker-code'),
                    controller: _code,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: Strings.workerCodeLabel),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('password'),
                    controller: _password,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(labelText: Strings.passwordLabel),
                  ),

                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      key: const Key('login-error'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4F2),
                        border: Border.all(color: Brand.danger),
                        borderRadius: BorderRadius.circular(Brand.radius),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline, size: 18, color: Brand.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error,
                              style: const TextStyle(color: Brand.danger, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('sign-in-button'),
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? Strings.signingIn : Strings.signIn),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'versión $appVersion',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Brand.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
