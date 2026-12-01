import 'package:dlm_app/src/about/about_screen.dart';
import 'package:dlm_app/src/about/updates.dart';
import 'package:dlm_app/src/app.dart';
import 'package:dlm_app/src/prefs/pref_providers.dart';
import 'package:dlm_core/dlm_core.dart';
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  const stable = ReleaseInfo(
    tag: 'v1.2.0',
    page: 'https://example.test/1.2.0',
    prerelease: false,
  );
  const beta = ReleaseInfo(
    tag: 'v1.3.0-rc.1',
    page: 'https://example.test/1.3.0-rc.1',
    prerelease: true,
  );

  test('stable skips a prerelease and beta may take it', () {
    expect(
      chooseUpdate([beta, stable], beta: false, current: '1.0.0')?.tag,
      'v1.2.0',
    );
    expect(
      chooseUpdate([beta, stable], beta: true, current: '1.2.0')?.tag,
      'v1.3.0-rc.1',
    );
    expect(chooseUpdate([stable], beta: false, current: '1.2.0'), isNull);
    expect(isNewerVersion('v1.2.0', '0.0.0-dev'), isTrue);
    expect(isNewerVersion('1.2.0', 'v1.2.0'), isFalse);
  });

  test('pre-releases rank by semantic-version precedence', () {
    expect(isNewerVersion('1.0.0', '1.0.0-beta.2'), isTrue);
    expect(isNewerVersion('1.0.0-beta.3', '1.0.0-beta.2'), isTrue);
    expect(isNewerVersion('1.0.0-beta.10', '1.0.0-beta.9'), isTrue);
    expect(isNewerVersion('1.0.0-rc.1', '1.0.0-beta.9'), isTrue);
    expect(isNewerVersion('1.0.0-beta.2', '1.0.0'), isFalse);
    expect(isNewerVersion('1.0.0-beta.2', '1.0.0-beta.2'), isFalse);
    expect(isNewerVersion('1.0.0-beta.2+7', 'v1.0.0-beta.2'), isFalse);
  });

  test('a Caskroom entry for the app means Homebrew installed it', () {
    expect(
      installedWithHomebrew(
        exists: (p) => p == '/opt/homebrew/Caskroom/dlm-app',
      ),
      isTrue,
    );
    expect(
      installedWithHomebrew(
        environment: {'HOMEBREW_PREFIX': '/custom'},
        exists: (p) => p == '/custom/Caskroom/dlm-app',
      ),
      isTrue,
    );
    expect(installedWithHomebrew(exists: (_) => false), isFalse);
  });

  appTest('checking reports a newer stable release', (tester) async {
    final h = await pumpApp(
      tester,
      overrides: [
        // Whether Homebrew owns the install is read from the machine the test
        // runs on (a developer's own cask included); this test is about the
        // other case.
        homebrewInstallProvider.overrideWithValue(false),
        releaseSourceProvider.overrideWithValue(
          () async => const [beta, stable],
        ),
      ],
    );
    h.container.read(routerProvider).go('/manage/about');
    await settle(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is DlmButton && w.label == 'Check for updates',
      ),
    );
    await settle(tester);
    expect(find.text('v1.2.0 is available'), findsOneWidget);
    await tester.drag(find.byType(AboutScreen), const Offset(0, -200));
    await settle(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is DlmDropdown && w.semanticLabel == 'Channel',
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Beta').last);
    await settle(tester);
    expect(h.container.read(updateChannelProvider), UpdateChannel.beta);
  });
}
