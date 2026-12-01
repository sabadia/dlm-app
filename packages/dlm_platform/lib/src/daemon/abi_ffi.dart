import 'dart:ffi' show Abi;

/// The name of the platform this process runs on, e.g. `macos_arm64`.
String currentAbi() => Abi.current().toString();
