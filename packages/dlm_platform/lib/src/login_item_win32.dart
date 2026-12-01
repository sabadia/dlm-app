import 'package:win32_registry/win32_registry.dart';

import 'login_item.dart';

/// [RunKey] over the registry (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`).
class Win32RunKey implements RunKey {
  /// Creates the access.
  const Win32RunKey();

  static const _path = r'Software\Microsoft\Windows\CurrentVersion\Run';

  T _with<T>(T Function(RegistryKey key) body) {
    final root = RegistryKey.openCurrentUser(RegistryAccess.readWrite);
    RegistryKey? key;
    try {
      key = root.create(_path);
      return body(key);
    } on Object catch (e) {
      // Every failure of the registry API is a refusal of the system.
      throw LoginItemException(e.toString());
    } finally {
      key?.close();
      root.close();
    }
  }

  @override
  String? read(String name) {
    try {
      return _with((k) => k.getString(name));
    } on LoginItemException {
      return null;
    }
  }

  @override
  void write(String name, String command) =>
      _with((k) => k.setValue(name, RegistryValue.string(command)));

  @override
  void delete(String name) {
    final key = RegistryKey.openCurrentUser(RegistryAccess.readWrite);
    RegistryKey? run;
    try {
      run = key.open(
        _path,
        config: const RegistryOpenConfig(access: RegistryAccess.readWrite),
      )..removeValue(name);
    } on Object {
      // A missing key or value: nothing to remove.
    } finally {
      run?.close();
      key.close();
    }
  }
}
