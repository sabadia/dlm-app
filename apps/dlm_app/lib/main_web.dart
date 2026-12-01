import 'dart:async';

import 'package:dlm_core/dlm_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/about/diagnostics_providers.dart';
import 'src/add/add_dialog.dart';
import 'src/app.dart';
import 'src/connection/connection_controller.dart';
import 'src/connection/local_daemon.dart';
import 'src/platform/capabilities.dart';
import 'src/platform/dropped_files.dart';
import 'src/platform/file_downloader.dart';
import 'src/platform/notification_permission.dart';
import 'src/platform/startup.dart' show notifierProvider;
import 'src/prefs/pref_providers.dart';
import 'src/web/dropped_files_registry.dart';
import 'src/web/web_connection.dart';
import 'src/web/web_downloader.dart';
import 'src/web/web_drop.dart';
import 'src/web/web_notifier.dart';
import 'src/web/web_storage.dart';

/// The web app: the dlm UI in a browser, served by the daemon it talks to.
///
/// Everything that needs the machine (a process to start, a file to open, a
/// tray) is off here (see [PlatformCapabilities.web]); the rest of the app is
/// the desktop app's.
void main() {
  final redactor = Redactor();
  // No files in a browser: the log is kept in memory and goes to the console.
  final logger = AppLogger.inMemory(
    redactor: redactor,
    sink: (line) => debugPrint(line),
  );
  unawaited(
    runZonedGuarded(
      () async {
        WidgetsFlutterBinding.ensureInitialized();
        FlutterError.onError = (details) => logger.error(
          'flutter error: ${details.exceptionAsString()}',
          stack: details.stack,
        );
        logger.info('dlm web app starting');
        final dropped = WebDroppedFiles();
        final notifier = WebNotifier();
        final prefs = PreferencesStore.withStorage(
          values: readStoredPreferences(),
          save: writeStoredPreferences,
        );
        runApp(
          ProviderScope(
            retry: dlmRetry,
            overrides: [
              connectionProvider.overrideWith(WebConnectionController.new),
              connectedSessionOverride,
              connectedTaskStoreOverride,
              appLoggerProvider.overrideWithValue(logger),
              redactorProvider.overrideWithValue(redactor),
              preferencesProvider.overrideWithValue(prefs),
              // One fixed server: the one that served this page.
              initialProfilesProvider.overrideWith(
                (ref) => [webProfile(ref.watch(webOriginProvider))],
              ),
              activeProfileProvider.overrideWith(
                (ref) => webProfile(ref.watch(webOriginProvider)),
              ),
              profileStoreProvider.overrideWithValue(MemoryProfileStore()),
              localDaemonProvider.overrideWithValue(MissingDaemon(const [])),
              dropZoneBuilderProvider.overrideWithValue(
                ({required highlight, required onDrop, required child}) =>
                    WebDropZone(
                      files: dropped,
                      highlight: highlight,
                      onDrop: onDrop,
                      child: child,
                    ),
              ),
              droppedListReaderProvider.overrideWithValue(dropped.readList),
              openedTorrentReaderProvider.overrideWithValue(
                dropped.readTorrent,
              ),
              notifierProvider.overrideWithValue(notifier),
              notificationPermissionProvider.overrideWithValue(notifier),
              fileDownloaderProvider.overrideWithValue(
                const AnchorFileDownloader(),
              ),
              platformCapabilitiesProvider.overrideWithValue(
                const PlatformCapabilities.web(),
              ),
            ],
            child: const DlmApp(),
          ),
        );
      },
      (error, stack) =>
          logger.error('uncaught error', error: error, stack: stack),
    ),
  );
}
