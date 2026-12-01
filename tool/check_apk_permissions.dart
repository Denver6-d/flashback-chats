// Release APK permission gate (docs/plan.md, section 10). Run from the repo root:
//   dart run tool/check_apk_permissions.dart            (builds, then checks)
//   dart run tool/check_apk_permissions.dart --no-build (checks an existing APK)
//
// Builds `flutter build apk --release` in app/, dumps the APK's permissions
// with aapt2 from the Android SDK, and fails on anything outside the allow-list.
// The only allowed entry is the app's own internal
// <applicationId>.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION added by AndroidX.
import 'dart:io';

const applicationId = 'io.github.denver6d.flashback';
const allowed = {'$applicationId.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'};
const apkPath = 'app/build/app/outputs/flutter-apk/app-release.apk';

String? _sdkRoot() {
  for (final v in ['ANDROID_HOME', 'ANDROID_SDK_ROOT']) {
    final p = Platform.environment[v];
    if (p != null && Directory(p).existsSync()) return p;
  }
  final props = File('app/android/local.properties');
  if (props.existsSync()) {
    for (final line in props.readAsLinesSync()) {
      if (line.startsWith('sdk.dir=')) {
        return line.substring(8).replaceAll(r'\\', r'\').replaceAll(r'\:', ':');
      }
    }
  }
  return null;
}

String? _aapt2(String sdk) {
  final bt = Directory('$sdk/build-tools');
  if (!bt.existsSync()) return null;
  final versions = bt.listSync().whereType<Directory>().toList()
    ..sort((a, b) => b.path.compareTo(a.path));
  final exe = Platform.isWindows ? 'aapt2.exe' : 'aapt2';
  for (final v in versions) {
    final f = File('${v.path}/$exe');
    if (f.existsSync()) return f.path;
  }
  return null;
}

Future<void> main(List<String> args) async {
  if (!args.contains('--no-build')) {
    stdout.writeln('Building release APK...');
    final build = await Process.start(
      'flutter',
      ['build', 'apk', '--release'],
      workingDirectory: 'app',
      runInShell: true,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await build.exitCode != 0) {
      stderr.writeln('check_apk_permissions: release build FAILED');
      exitCode = 1;
      return;
    }
  }

  if (!File(apkPath).existsSync()) {
    stderr.writeln('check_apk_permissions: $apkPath not found');
    exitCode = 1;
    return;
  }
  final sdk = _sdkRoot();
  final aapt2 = sdk == null ? null : _aapt2(sdk);
  if (aapt2 == null) {
    stderr.writeln('check_apk_permissions: aapt2 not found in the Android SDK build-tools');
    exitCode = 1;
    return;
  }

  final r = await Process.run(aapt2, ['dump', 'permissions', apkPath]);
  if (r.exitCode != 0) {
    stderr.writeln('check_apk_permissions: aapt2 failed\n${r.stderr}');
    exitCode = 1;
    return;
  }

  // aapt2 prints "permission: <declared>" and "uses-permission: name='<used>'".
  final found = <String>{};
  for (final line in (r.stdout as String).split('\n')) {
    final t = line.trim();
    final declared = RegExp(r'^permission:\s*(\S+)').firstMatch(t);
    final used = RegExp(r"^uses-permission(?:-sdk-23)?:\s*name='([^']+)'").firstMatch(t);
    final name = declared?.group(1) ?? used?.group(1);
    if (name != null) found.add(name);
  }

  stdout.writeln('Release APK permissions (${found.length}):');
  for (final p in found.toList()..sort()) {
    stdout.writeln('  $p${allowed.contains(p) ? '  [allowed]' : '  [DENIED]'}');
  }
  final denied = found.difference(allowed);
  if (denied.isEmpty) {
    stdout.writeln('check_apk_permissions: OK');
  } else {
    stderr.writeln('check_apk_permissions: FAILED, not allowed: ${denied.join(', ')}');
    exitCode = 1;
  }
}
