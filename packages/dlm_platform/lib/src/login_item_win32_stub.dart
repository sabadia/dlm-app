import 'login_item.dart';

/// [RunKey] over the Windows registry. There is none here (this build has no
/// ffi), so every use says so.
class Win32RunKey implements RunKey {
  /// Creates the access.
  const Win32RunKey();

  @override
  String? read(String name) => null;

  @override
  void write(String name, String command) =>
      throw const LoginItemException('the Windows registry is not available');

  @override
  void delete(String name) {}
}
