import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// The facts about the machine the app runs on, safe to ask in a browser.
///
/// `dart:io`'s [Platform] throws `UnsupportedError` on the web. Asking this
/// instead gives the same answers on the desktop and neutral ones in a browser
/// (no environment, `web` as the operating system), so a screen can show an
/// "About" line or pick a skin without a web special case.
final class PlatformInfo {
  /// The facts of this process.
  const PlatformInfo();

  /// The process environment; empty in a browser.
  Map<String, String> get environment =>
      kIsWeb ? const {} : Platform.environment;

  /// `macos`, `linux`, `windows`, ... or `web`.
  String get operatingSystem => kIsWeb ? 'web' : Platform.operatingSystem;

  /// The operating system's version string; empty in a browser.
  String get operatingSystemVersion =>
      kIsWeb ? '' : Platform.operatingSystemVersion;

  /// Whether this is macOS (never in a browser).
  bool get isMacOS => !kIsWeb && Platform.isMacOS;

  /// Whether this is Linux (never in a browser).
  bool get isLinux => !kIsWeb && Platform.isLinux;

  /// Whether this is Windows (never in a browser).
  bool get isWindows => !kIsWeb && Platform.isWindows;

  /// `/` or `\`; `/` in a browser.
  String get pathSeparator => kIsWeb ? '/' : Platform.pathSeparator;
}

/// The facts about this machine.
const platformInfo = PlatformInfo();
