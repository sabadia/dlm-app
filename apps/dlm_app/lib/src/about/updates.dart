import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dlm_core/dlm_core.dart';
import 'package:dlm_l10n/dlm_l10n.dart';
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/platform_info.dart';
import '../prefs/pref_providers.dart';
import 'diagnostics_providers.dart';

/// One published build.
class ReleaseInfo {
  /// Creates a release.
  const ReleaseInfo({
    required this.tag,
    required this.page,
    required this.prerelease,
  });

  /// Reads a GitHub release object. Null when it has no tag.
  static ReleaseInfo? fromJson(Map<Object?, Object?> json) {
    final tag = json['tag_name'];
    if (tag is! String || tag.isEmpty) return null;
    final page = json['html_url'];
    return ReleaseInfo(
      tag: tag,
      page: page is String ? page : '',
      prerelease: json['prerelease'] == true,
    );
  }

  /// The tag, such as `v1.2.0`.
  final String tag;

  /// The release page.
  final String page;

  /// Whether GitHub marks it as a prerelease.
  final bool prerelease;
}

/// The newest release newer than [current], or null when nothing qualifies.
///
/// Stable ignores prereleases. The list is taken in order, newest first, which
/// is how the GitHub releases API returns it.
ReleaseInfo? chooseUpdate(
  List<ReleaseInfo> releases, {
  required bool beta,
  required String current,
}) {
  for (final release in releases) {
    if (!beta && release.prerelease) continue;
    if (isNewerVersion(release.tag, current)) return release;
  }
  return null;
}

/// The oldest daemon that has the archive.
const String minArchiveDaemon = '0.8.0';

/// Whether [remote] is a higher version than [current], by semantic-version
/// precedence: `1.0.0` is newer than `1.0.0-beta.2`, and `1.0.0-beta.3` than
/// `1.0.0-beta.2`. A leading `v` is ignored. Build metadata after `+` is
/// ignored.
bool isNewerVersion(String remote, String current) {
  final a = _numbers(remote);
  final b = _numbers(current);
  final count = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < count; i++) {
    final left = i < a.length ? a[i] : 0;
    final right = i < b.length ? b[i] : 0;
    if (left != right) return left > right;
  }
  return _comparePre(_pre(remote), _pre(current)) > 0;
}

String _core(String version) =>
    version.replaceFirst(RegExp('^v'), '').split('+').first;

List<int> _numbers(String version) => [
  for (final part in _core(version).split('-').first.split('.'))
    int.tryParse(part) ?? 0,
];

/// The pre-release identifiers (`beta`, `2` in `1.0.0-beta.2`); empty for a
/// release.
List<String> _pre(String version) {
  final core = _core(version);
  final dash = core.indexOf('-');
  return dash < 0 ? const [] : core.substring(dash + 1).split('.');
}

/// -1, 0 or 1. A release (no identifiers) ranks above any pre-release;
/// numbers rank below words and compare as numbers.
int _comparePre(List<String> a, List<String> b) {
  if (a.isEmpty || b.isEmpty) {
    return a.isEmpty == b.isEmpty ? 0 : (a.isEmpty ? 1 : -1);
  }
  for (var i = 0; i < a.length && i < b.length; i++) {
    final x = int.tryParse(a[i]);
    final y = int.tryParse(b[i]);
    final c = switch ((x, y)) {
      (final int x, final int y) => x.compareTo(y),
      (int(), null) => -1,
      (null, int()) => 1,
      _ => a[i].compareTo(b[i]),
    };
    if (c != 0) return c.sign;
  }
  return a.length.compareTo(b.length).sign;
}

/// Whether Homebrew installed this app. A cask copies the app into
/// Applications, so the app's own path says nothing; the cask's directory in
/// the Caskroom does.
bool installedWithHomebrew({
  Map<String, String>? environment,
  bool Function(String path)? exists,
}) {
  final env = environment ?? platformInfo.environment;
  bool present(String path) =>
      exists != null ? exists(path) : Directory(path).existsSync();
  final prefixes = {?env['HOMEBREW_PREFIX'], '/opt/homebrew', '/usr/local'};
  return prefixes.any((prefix) => present('$prefix/Caskroom/dlm-app'));
}

/// Whether updates belong to Homebrew. Tests substitute their own.
final homebrewInstallProvider = Provider<bool>(
  (ref) => platformInfo.isMacOS && installedWithHomebrew(),
);

/// Reads the published releases. Tests substitute their own.
final releaseSourceProvider = Provider<Future<List<ReleaseInfo>> Function()>(
  (ref) => fetchGitHubReleases,
);

/// The releases of `sabadia/dlm-app` on GitHub.
Future<List<ReleaseInfo>> fetchGitHubReleases() async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse('https://api.github.com/repos/sabadia/dlm-app/releases'),
    );
    request.headers.set(HttpHeaders.userAgentHeader, 'dlm-app');
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/vnd.github+json',
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw HttpException('releases ${response.statusCode}');
    }
    final json = jsonDecode(body);
    if (json is! List<Object?>) throw const FormatException('releases');
    return [
      for (final item in json)
        if (item is Map<Object?, Object?>)
          if (ReleaseInfo.fromJson(item) case final release?) release,
    ];
  } finally {
    client.close(force: true);
  }
}

/// The update channel and the check. Linux can open the release page. The
/// other systems install through their updater once packaging exists.
class UpdateSection extends ConsumerStatefulWidget {
  /// Creates the section.
  const UpdateSection({super.key});

  @override
  ConsumerState<UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends ConsumerState<UpdateSection> {
  var _busy = false;
  var _checked = false;
  var _failed = false;
  ReleaseInfo? _offer;

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final releases = await ref.read(releaseSourceProvider)();
      if (!mounted) return;
      final beta = ref.read(updateChannelProvider) == UpdateChannel.beta;
      setState(() {
        _offer = chooseUpdate(releases, beta: beta, current: appVersion);
        _checked = true;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _offer = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final channel = ref.watch(updateChannelProvider);
    final brew = ref.watch(homebrewInstallProvider);
    final message = _failed
        ? l.ab_check_failed
        : _offer != null
        ? brew
              ? l.ab_available_brew(_offer!.tag)
              : l.ab_available(_offer!.tag)
        : _checked
        ? l.ab_up_to_date
        : null;
    return DlmFormGroup(
      title: l.ab_updates,
      children: [
        DlmFormRow(
          label: l.ab_channel,
          control: SizedBox(
            width: 220,
            child: DlmDropdown<UpdateChannel>(
              semanticLabel: l.ab_channel,
              value: channel,
              choices: [
                DlmChoice(
                  value: UpdateChannel.stable,
                  label: l.ab_channel_stable,
                ),
                DlmChoice(value: UpdateChannel.beta, label: l.ab_channel_beta),
              ],
              onChanged: (value) => unawaited(
                ref.read(updateChannelProvider.notifier).set(value),
              ),
            ),
          ),
        ),
        DlmFormRow(
          label: l.ab_check,
          description: message,
          control: DlmButton(
            label: _busy ? l.ab_checking : l.ab_check,
            onPressed: _busy ? null : () => unawaited(_check()),
          ),
        ),
        if (_offer != null && platformInfo.isLinux && _offer!.page.isNotEmpty)
          DlmFormRow(
            label: l.ab_open_release,
            control: DlmButton(
              label: l.ab_open_release,
              onPressed: () => unawaited(openReleasePage(_offer!.page)),
            ),
          ),
      ],
    );
  }
}

/// Opens a release page. Linux uses this; the other systems install through
/// their updater once packaging exists.
Future<void> openReleasePage(String url) async {
  if (platformInfo.isMacOS) {
    await Process.run('open', [url]);
  } else if (platformInfo.isWindows) {
    await Process.run('cmd', ['/c', 'start', '', url]);
  } else {
    await Process.run('xdg-open', [url]);
  }
}
