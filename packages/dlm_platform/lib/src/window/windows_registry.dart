import 'package:win32_registry/win32_registry.dart';

import 'windows_appearance.dart';

/// [UserRegistry] over the Windows registry (HKCU).
class Win32UserRegistry implements UserRegistry {
  /// Creates the registry access.
  const Win32UserRegistry();

  T? _with<T>(String path, T? Function(RegistryKey key) read) {
    RegistryKey? root;
    RegistryKey? key;
    try {
      root = RegistryKey.openCurrentUser();
      key = root.open(path);
      return read(key);
    } on Object {
      // A missing key or value simply means the setting is not present.
      return null;
    } finally {
      key?.close();
      root?.close();
    }
  }

  @override
  int? readInt(String path, String name) => _with(path, (k) => k.getInt(name));

  @override
  String? readString(String path, String name) =>
      _with(path, (k) => k.getString(name));
}
