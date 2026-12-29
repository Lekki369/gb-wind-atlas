import 'package:shared_preferences/shared_preferences.dart';

import 'copies.dart';

/// Keeps copies on the device.
final class PreferencesStore implements CopyStore {
  const PreferencesStore(this._preferences);

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String name) => _preferences.getString(name);

  @override
  Future<void> write(String name, String text) =>
      _preferences.setString(name, text);
}
