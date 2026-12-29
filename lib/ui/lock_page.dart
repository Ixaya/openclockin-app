/// Puerta de desbloqueo: PIN de 4 dígitos o biometría del teléfono.
library;

import 'package:material_ui/material_ui.dart';

import '../services/biometric_gate.dart';
import '../services/session_controller.dart';
import 'strings.dart';
import 'theme.dart';

class LockPage extends StatefulWidget {
  const LockPage({super.key, required this.controller});

  final SessionController controller;

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  final _pin = TextEditingController();
  String? _error;
  bool _working = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submitPin() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    final ok = await widget.controller.unlockWithPin(_pin.text.trim());
    if (!mounted) return;
    setState(() {
      _working = false;
      if (!ok) _error = Strings.wrongPin;
    });
  }

  Future<void> _submitBiometrics() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    final outcome = await widget.controller.unlockWithBiometrics();
    if (!mounted) return;
    setState(() {
      _working = false;
      if (outcome == UnlockOutcome.failed) _error = 'No se reconoció la huella o el rostro.';
      if (outcome == UnlockOutcome.unavailable) _error = 'Este teléfono no tiene biometría configurada.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final hasPin = controller.session?.hasPin ?? false;
    final hasBiometrics = controller.session?.biometricsEnabled ?? false;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.lock_outline, size: 40, color: Brand.blue),
                  const SizedBox(height: 16),
                  const Text(
                    Strings.unlockTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    controller.session?.workerCode ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Brand.muted),
                  ),
                  const SizedBox(height: 24),
                  if (hasPin) ...[
                    TextField(
                      key: const Key('lock-pin'),
                      controller: _pin,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _submitPin(),
                      decoration: const InputDecoration(labelText: Strings.unlockPinLabel),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      key: const Key('lock-submit'),
                      onPressed: _working ? null : _submitPin,
                      child: const Text(Strings.unlockPin),
                    ),
                  ],
                  if (hasBiometrics) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const Key('lock-biometrics'),
                      onPressed: _working ? null : _submitBiometrics,
                      child: const Text(Strings.unlockBiometrics),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      key: const Key('lock-error'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Brand.danger, fontSize: 14),
                    ),
                  ],
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () => controller.signOut(),
                    child: const Text(Strings.signOut),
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
