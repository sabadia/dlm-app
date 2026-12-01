import 'windows_appearance.dart';

/// [UserRegistry] over the Windows registry. There is none here (this build
/// has no ffi), so nothing is found.
class Win32UserRegistry implements UserRegistry {
  /// Creates the registry access.
  const Win32UserRegistry();

  @override
  int? readInt(String path, String name) => null;

  @override
  String? readString(String path, String name) => null;
}
