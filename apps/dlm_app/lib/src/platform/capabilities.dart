import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the running build can do. The desktop app can do everything; the web
/// app runs in a browser, on a daemon that may be on another machine, and
/// cannot start processes, reach the file system or sit in a tray.
///
/// Screens ask this instead of asking which platform they are on, so a feature
/// is hidden for a stated reason and shown again by changing one value.
class PlatformCapabilities {
  /// The desktop app.
  const PlatformCapabilities({
    this.managesDaemon = true,
    this.multiServer = true,
    this.canOpenLocalFiles = true,
    this.hasTray = true,
    this.globalHotkeys = true,
    this.clipboardWatch = true,
    this.selfUpdate = true,
    this.launchAtLogin = true,
    this.browserDownload = false,
    this.browserNotifications = false,
    this.isWeb = false,
  });

  /// The web app.
  const PlatformCapabilities.web()
    : managesDaemon = false,
      multiServer = false,
      canOpenLocalFiles = false,
      hasTray = false,
      globalHotkeys = false,
      clipboardWatch = false,
      selfUpdate = false,
      launchAtLogin = false,
      browserDownload = true,
      browserNotifications = true,
      isWeb = true;

  /// The app starts, updates and stops the daemon it talks to.
  final bool managesDaemon;

  /// The user can add other servers and switch between them.
  final bool multiServer;

  /// A finished file can be opened, or shown in a folder, on this machine.
  final bool canOpenLocalFiles;

  /// There is a tray or menu-bar icon.
  final bool hasTray;

  /// System-wide keyboard shortcuts work.
  final bool globalHotkeys;

  /// Copied links can be picked up from the clipboard by themselves.
  final bool clipboardWatch;

  /// The app can replace itself with a newer version.
  final bool selfUpdate;

  /// The app can start with the computer.
  final bool launchAtLogin;

  /// A finished file can be saved through the browser's download.
  final bool browserDownload;

  /// The page can show system notifications through the browser.
  final bool browserNotifications;

  /// This is the web app.
  final bool isWeb;
}

/// The capabilities of this build; the web entry point overrides it.
final platformCapabilitiesProvider = Provider<PlatformCapabilities>(
  (ref) => const PlatformCapabilities(),
);
