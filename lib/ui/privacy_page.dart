/// Privacidad y bloqueo: consentimiento de ubicación, geocerca del centro y
/// llave del teléfono (PIN / biometría).
library;

import 'package:material_ui/material_ui.dart';

import '../data/session_store.dart';
import '../services/session_controller.dart';
import 'strings.dart';
import 'theme.dart';

class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key, required this.controller});

  final SessionController controller;

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  final _pin = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _radius = TextEditingController();
  bool _biometrics = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final geofence = widget.controller.geofence;
    if (geofence != null) {
      _lat.text = geofence.latitude.toString();
      _lng.text = geofence.longitude.toString();
      _radius.text = geofence.radiusMeters.toStringAsFixed(0);
    }
    _biometrics = widget.controller.session?.biometricsEnabled ?? false;
  }

  @override
  void dispose() {
    _pin.dispose();
    _lat.dispose();
    _lng.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _savePin() async {
    final pin = _pin.text.trim();
    if (pin.length != 4 || int.tryParse(pin) == null) {
      _say('El PIN son 4 dígitos.');
      return;
    }
    setState(() => _saving = true);
    await widget.controller.setPin(pin);
    setState(() => _saving = false);
    _say(Strings.saved);
  }

  Future<void> _toggleBiometrics(bool value) async {
    setState(() => _saving = true);
    await widget.controller.setBiometrics(value);
    setState(() {
      _biometrics = value;
      _saving = false;
    });
  }

  Future<void> _saveGeofence() async {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    final radius = double.tryParse(_radius.text.trim());
    if (lat == null || lng == null || radius == null || radius <= 0) {
      _say('Revisa las coordenadas y el radio en metros.');
      return;
    }
    await widget.controller.saveGeofence(
      GeofenceConfig(latitude: lat, longitude: lng, radiusMeters: radius),
    );
    _say(Strings.saved);
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.privacyTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          const Text(Strings.locationConsentTitle, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text(Strings.locationConsentBody, style: TextStyle(fontSize: 14, color: Brand.muted)),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('consent-switch'),
            contentPadding: EdgeInsets.zero,
            value: controller.locationConsent,
            onChanged: (value) => controller.setLocationConsent(value),
            title: const Text(Strings.locationConsentAccept, style: TextStyle(fontSize: 14)),
          ),
          const SizedBox(height: 24),
          const Text(Strings.geofenceTitle, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text(Strings.geofenceHelp, style: TextStyle(fontSize: 13, color: Brand.muted)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('geofence-lat'),
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Latitud'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('geofence-lng'),
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Longitud'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('geofence-radius'),
            controller: _radius,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Radio en metros'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _saveGeofence, child: const Text(Strings.saveArea)),
          const SizedBox(height: 24),
          const Text(Strings.appLockTitle, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text(Strings.appLockBody, style: TextStyle(fontSize: 14, color: Brand.muted)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pin-field'),
            controller: _pin,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: const InputDecoration(labelText: Strings.unlockPinLabel),
          ),
          OutlinedButton(
            key: const Key('save-pin'),
            onPressed: _saving ? null : _savePin,
            child: const Text(Strings.pinSet),
          ),
          SwitchListTile(
            key: const Key('biometrics-switch'),
            contentPadding: EdgeInsets.zero,
            value: _biometrics,
            onChanged: _saving ? null : _toggleBiometrics,
            title: const Text(Strings.biometrics, style: TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
