/// La cola en el almacenamiento del teléfono (`shared_preferences`).
library;

import 'package:shared_preferences/shared_preferences.dart';

import 'punch_queue.dart';

class PrefsQueueStorage implements QueueStorage {
  PrefsQueueStorage(this._prefs);

  static Future<PrefsQueueStorage> open() async =>
      PrefsQueueStorage(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  @override
  Future<String?> read() async => _prefs.getString(PunchQueue.storageKey);

  @override
  Future<void> write(String value) async {
    await _prefs.setString(PunchQueue.storageKey, value);
  }
}
