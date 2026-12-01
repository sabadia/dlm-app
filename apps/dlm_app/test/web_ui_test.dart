import 'package:dlm_app/src/app.dart';
import 'package:dlm_app/src/connection/connection_controller.dart';
import 'package:dlm_app/src/manage/engine_group.dart';
import 'package:dlm_app/src/manage/log_view.dart';
import 'package:dlm_app/src/manage/servers_group.dart';
import 'package:dlm_app/src/platform/capabilities.dart';
import 'package:dlm_app/src/platform/file_downloader.dart';
import 'package:dlm_app/src/shell/shell_state.dart';
import 'package:dlm_app/src/web/web_connection.dart';
import 'package:dlm_core/dlm_core.dart' show daemonRepositoryProvider;
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'daemon_access_test.dart' as access show FakeDaemon;
import 'support/app_harness.dart';
import 'support/fakes.dart';

/// A connection that is at the sign-in; records the attempts.
class FakeSignIn extends ConnectionController {
  FakeSignIn(this.first);

  final LoginRequiredStatus first;
  final List<(String, String)> attempts = [];
  bool signedOut = false;

  @override
  ConnectionStatus build() => first;

  @override
  Future<void> signIn(String username, String password) async {
    attempts.add((username, password));
    state = LoginRequiredStatus(
      first.profile,
      failure: WebLoginFailure.wrongCredentials,
    );
  }

  @override
  Future<void> signOut() async => signedOut = true;
}

class RecordingDownloader implements FileDownloader {
  final paths = <String>[];

  @override
  void save(String path) => paths.add(path);
}

const web = PlatformCapabilities.web();

/// A settings group by its title; the skin may draw the title in its own case.
Finder formGroup(String title) => find.byWidgetPredicate(
  (w) => w is DlmFormGroup && w.title == title,
  skipOffstage: false,
);

/// Scrolls the page that holds [anchor] (the preferences page when null) to its
/// end, so every group that exists has been built (a list only builds what is
/// near the window; scrolling also drops what was at the top).
Future<void> scrollToEnd(WidgetTester tester, {Finder? anchor}) async {
  final list = anchor == null
      ? find.byType(Scrollable).last
      : find.ancestor(of: anchor, matching: find.byType(Scrollable)).first;
  for (var i = 0; i < 6; i++) {
    await tester.drag(list, const Offset(0, -2000));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await settle(tester);
}

void main() {
  final profile = webProfile('http://nas.lan:17171');

  Future<FakeSignIn> pumpLogin(
    WidgetTester tester,
    LoginRequiredStatus status, {
    PlatformCapabilities caps = web,
  }) async {
    final fake = FakeSignIn(status);
    await pumpApp(
      tester,
      connection: () => fake,
      overrides: [platformCapabilitiesProvider.overrideWithValue(caps)],
    );
    return fake;
  }

  group('the sign-in screen', () {
    appTest('names the server and asks for a username and password', (
      tester,
    ) async {
      await pumpLogin(tester, LoginRequiredStatus(profile));
      expect(
        find.text(
          'Sign in to nas.lan with the username and password set for it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Username'), findsWidgets);
      expect(find.text('Password'), findsWidgets);
      expect(find.byType(EditableText), findsNWidgets(2));
      // Nothing is wrong yet, so nothing says so.
      expect(find.text('The username or password is wrong.'), findsNothing);
    });

    appTest('says why it is shown after a session ended', (tester) async {
      await pumpLogin(tester, LoginRequiredStatus(profile, sessionEnded: true));
      expect(find.text('Your session ended. Sign in again.'), findsOneWidget);
    });

    for (final (failure, text) in [
      (WebLoginFailure.wrongCredentials, 'The username or password is wrong.'),
      (
        WebLoginFailure.throttled,
        'Too many attempts. Wait a little, then try again.',
      ),
      (WebLoginFailure.failed, 'Could not sign in: no route to the server'),
    ]) {
      appTest('says what went wrong: $failure', (tester) async {
        await pumpLogin(
          tester,
          LoginRequiredStatus(
            profile,
            failure: failure,
            reason: 'no route to the server',
          ),
        );
        expect(find.text(text), findsOneWidget);
      });
    }

    appTest('sends what was typed and shows the refusal', (tester) async {
      final fake = await pumpLogin(tester, LoginRequiredStatus(profile));
      await tester.enterText(find.byType(EditableText).at(0), 'admin');
      await tester.enterText(find.byType(EditableText).at(1), 'a password');
      await tester.tap(
        find.byWidgetPredicate((w) => w is DlmButton && w.label == 'Sign in'),
      );
      await settle(tester);
      expect(fake.attempts, [('admin', 'a password')]);
      expect(find.text('The username or password is wrong.'), findsOneWidget);
    });

    appTest('does nothing until both fields are filled', (tester) async {
      final fake = await pumpLogin(tester, LoginRequiredStatus(profile));
      await tester.enterText(find.byType(EditableText).at(0), 'admin');
      await tester.tap(
        find.byWidgetPredicate((w) => w is DlmButton && w.label == 'Sign in'),
      );
      await settle(tester);
      expect(fake.attempts, isEmpty);
    });

    appTest('has no way off the server that served the page', (tester) async {
      await pumpLogin(tester, LoginRequiredStatus(profile));
      expect(find.text('Use this computer'), findsNothing);
    });

    appTest('the desktop app, with a server the person chose, has one', (
      tester,
    ) async {
      await pumpLogin(
        tester,
        LoginRequiredStatus(profile),
        caps: const PlatformCapabilities(),
      );
      expect(find.text('Use this computer'), findsOneWidget);
    });
  });

  group('what the web app leaves out', () {
    appTest('the desktop keeps its tray, startup and shortcut settings', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.container.read(routerProvider).go('/manage/preferences');
      await settle(tester);
      // The top of the page, then (the page builds what is near the window) its
      // end.
      expect(find.text('Keep DLM running in the background'), findsOneWidget);
      expect(find.text('Watch the clipboard for links'), findsOneWidget);
      expect(formGroup('Startup'), findsOneWidget);
      await scrollToEnd(tester);
      expect(formGroup('Global shortcuts'), findsOneWidget);
    });

    appTest('the web app has none of them, and keeps the rest', (tester) async {
      final h = await pumpApp(
        tester,
        overrides: [platformCapabilitiesProvider.overrideWithValue(web)],
      );
      h.container.read(routerProvider).go('/manage/preferences');
      await settle(tester);
      expect(find.text('Keep DLM running in the background'), findsNothing);
      expect(find.text('Watch the clipboard for links'), findsNothing);
      expect(formGroup('Startup'), findsNothing);
      // What a browser can do stays, the notification switch included.
      expect(
        find.text('Tell me when a download finishes or fails'),
        findsOneWidget,
      );
      await scrollToEnd(tester);
      expect(formGroup('Global shortcuts'), findsNothing);
      expect(formGroup('Asking first'), findsOneWidget);
    });

    appTest('the daemon page has no engines or servers on the web', (
      tester,
    ) async {
      final h = await pumpApp(
        tester,
        overrides: [
          platformCapabilitiesProvider.overrideWithValue(web),
          daemonRepositoryProvider.overrideWithValue(access.FakeDaemon()),
        ],
      );
      h.container.read(routerProvider).go('/manage/daemon');
      await settle(tester);
      await scrollToEnd(tester, anchor: find.byType(LogView));
      expect(find.byType(EngineGroup, skipOffstage: false), findsNothing);
      expect(find.byType(ServersGroup, skipOffstage: false), findsNothing);
    });

    appTest('the desktop daemon page keeps them', (tester) async {
      final h = await pumpApp(
        tester,
        overrides: [
          daemonRepositoryProvider.overrideWithValue(access.FakeDaemon()),
        ],
      );
      h.container.read(routerProvider).go('/manage/daemon');
      await settle(tester);
      await scrollToEnd(tester, anchor: find.byType(LogView));
      expect(find.byType(ServersGroup, skipOffstage: false), findsOneWidget);
      expect(find.byType(EngineGroup, skipOffstage: false), findsOneWidget);
    });
  });

  group('saving a finished file', () {
    Future<RecordingDownloader> pumpWith(
      WidgetTester tester, {
      required PlatformCapabilities caps,
      required String status,
    }) async {
      final downloader = RecordingDownloader();
      final h = await pumpApp(
        tester,
        tasks: [task('t1', name: 'movie.mkv', status: status, size: 100)],
        overrides: [
          platformCapabilitiesProvider.overrideWithValue(caps),
          fileDownloaderProvider.overrideWithValue(downloader),
        ],
      );
      h.container.read(selectionProvider.notifier).set({'t1'});
      await settle(tester);
      return downloader;
    }

    final button = find.byWidgetPredicate(
      (w) => w is DlmButton && w.label == 'Download to this computer',
    );

    appTest('a finished download has a button that saves it', (tester) async {
      final downloader = await pumpWith(tester, caps: web, status: 'completed');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await settle(tester);
      expect(downloader.paths, ['/v1/tasks/t1/content']);
    });

    appTest('a download still running has none', (tester) async {
      await pumpWith(tester, caps: web, status: 'running');
      expect(button, findsNothing);
    });

    appTest('the desktop app opens files where they are, so has none', (
      tester,
    ) async {
      await pumpWith(
        tester,
        caps: const PlatformCapabilities(),
        status: 'completed',
      );
      expect(button, findsNothing);
    });
  });

  group('the path of a file on the server', () {
    test('is the content of the task, or one file of it', () {
      expect(taskContentPath('t1'), '/v1/tasks/t1/content');
      expect(taskContentPath('t1', file: 3), '/v1/tasks/t1/content?file=3');
      expect(taskContentPath('t1', file: 0), '/v1/tasks/t1/content?file=0');
    });

    test('keeps an odd id from changing the path', () {
      expect(taskContentPath('a/b c'), '/v1/tasks/a%2Fb%20c/content');
      expect(taskContentPath('../x'), '/v1/tasks/..%2Fx/content');
    });
  });

  test('the web capabilities switch off what needs the machine', () {
    const c = PlatformCapabilities.web();
    expect(c.isWeb, isTrue);
    for (final off in [
      c.managesDaemon,
      c.multiServer,
      c.canOpenLocalFiles,
      c.hasTray,
      c.globalHotkeys,
      c.clipboardWatch,
      c.selfUpdate,
      c.launchAtLogin,
    ]) {
      expect(off, isFalse);
    }
    expect(c.browserDownload, isTrue);
    expect(c.browserNotifications, isTrue);
    const d = PlatformCapabilities();
    expect(d.isWeb, isFalse);
    expect(d.browserDownload, isFalse);
    expect(d.managesDaemon && d.multiServer && d.hasTray, isTrue);
  });
}
