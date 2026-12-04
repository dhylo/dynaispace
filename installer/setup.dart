// Copyright 2026 DynaiSpace. All rights reserved.
// Installs dynaispace MSIX and adds required certificate if missing.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

void main(List<String> args) async {
  // Certificate SHA1 thumbprint to check/install
  const certThumbprint = '083ef188d66ae6201e1e18e583dd13cc78386d0870';
  const repo = 'dhylo/dynaispace-release';
  const releaseName = 'v0.6.4-alpha';
  const msixPattern = 'dynaispace-*.msix';
  const cerName = 'dynaispace.cer';

  final tempDir = Directory.systemTemp.childDirectory('dynaispace-setup');
  if (tempDir.existsSync()) {
    await tempDir.delete(recursive: true);
  }
  await tempDir.create(recursive: true);

  stdout.write('DynaiSpace Installer\n');
  stdout.write('Checking GitHub release... ');

  final release = await _getLatestRelease(repo, releaseName);
  if (release == null) {
    stderr.writeln('Failed to fetch release info.');
    exit(1);
  }

  final msixAsset = release.assets.firstWhere(
    (a) => a.name.endsWith('.msix'),
    orElse: () => throw Exception('MSIX asset not found'),
  );
  final cerAsset = release.assets.firstWhere(
    (a) => a.name == cerName,
    orElse: () => throw Exception('CER asset not found'),
  );

  stdout.writeln('OK');
  stdout.write('Downloading ${msixAsset.name}... ');

  final msixPath = await _download(tempDir, msixAsset);
  stdout.writeln('${msixPath.lengthSync()} bytes');

  stdout.write('Downloading ${cerAsset.name}... ');

  final cerPath = await _download(tempDir, cerAsset);
  stdout.writeln('${cerPath.lengthSync()} bytes');

  stdout.write('Checking certificate... ');

  final certInstalled = await _checkCertificate(certThumbprint);
  if (!certInstalled) {
    stdout.writeln('MISSING');
    stdout.writeln('Certificate required for sideloading. Installing...');

    if (await _installCertificate(certPath)) {
      stdout.writeln('Certificate installed successfully.');
    } else {
      stderr.writeln('Certificate installation failed.');
      await tempDir.delete(recursive: true);
      exit(1);
    }
  } else {
    stdout.writeln('OK');
  }

  stdout.write('Installing ${msixPath.basename}... ');

  if (await _installMsix(msixPath)) {
    stdout.writeln('SUCCESS');
  } else {
    stderr.writeln('Installation failed.');
    await tempDir.delete(recursive: true);
    exit(1);
  }

  await tempDir.delete(recursive: true);
  stdout.writeln('DynaiSpace installed successfully.');
}

Future<Map<String, dynamic>> _getLatestRelease(
  String repo,
  String tagName,
) async {
  final url = Uri.parse('https://api.github.com/repos/$repo/releases/tags/$tagName');
  final response = await HttpClient().getUrl(url);
  response.headers.add('User-Agent', 'DynaiSpace-Setup/1.0');
  final cliResponse = await response.close();
  final body = await cliResponse.transform(utf8.decoder).join();

  if (cliResponse.statusCode != 200) {
    throw Exception('GitHub API error: $cliResponse.statusCode');
  }

  return jsonDecode(body) as Map<String, dynamic>;
}

Future<File> _download(Directory dir, Map<String, dynamic> asset) async {
  final url = Uri.parse(asset['browser_download_url'] as String);
  final filename = asset['name'] as String;
  final filePath = dir.childFile(filename);

  final client = HttpClient();
  final request = await client.getUrl(url);
  request.headers.add('User-Agent', 'DynaiSpace-Setup/1.0');

  final response = await request.close();
  final bytes = await response.expand((chunk) => chunk).toList();
  await filePath.writeAsBytes(bytes);

  client.close();
  return filePath;
}

Future<bool> _checkCertificate(String thumbprint) async {
  try {
    final certUtil = Process.start(
      'certutil',
      ['-store', 'TrustedPeople'],
      options: ProcessStartOption.inheritStderr,
    );

    final output = await certUtil.stdout.transform(utf8.decoder).join();
    final stderr = await certUtil.stderr.transform(utf8.decoder).join();

    if (certUtil.exitCode != 0) {
      return false;
    }

    return output.contains(thumbprint.toLowerCase());
  } on ProcessException {
    return false;
  }
}

Future<bool> _installCertificate(File cerPath) async {
  final certUtil = 'certutil';
  final args = ['-addstore', '-f', 'TrustedPeople', cerPath.path];

  // Check if admin (via UAC) is needed
  final isAdmin = await _isUserAdmin();
  if (!isAdmin) {
    // Re-run with elevated privileges
    final script = '''
$certUtil -addstore -f TrustedPeople "${cerPath.path.replaceFirst('"', '\\"')}"
''';
    final tempScript = Directory.systemTemp
        .childFile('_install-cert.ps1')
      ..createSync()
      ..writeAsStringSync(script);

    try {
      final start = StartProcess(
        'powershell',
        ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', tempScript.path],
        verb: 'RunAs',
      );
      await start.completed;
      final result = await start.exitCode;
      return result == 0;
    } finally {
      await tempScript.delete();
    }
  }

  // Already admin, run directly
  final proc = await Process.start(certUtil, args);
  final exit = await proc.exitCode;
  return exit == 0;
}

Future<bool> _installMsix(File msixPath) async {
  final psScript = '''
Add-AppxPackage -Path "${msixPath.path.replaceFirst('"', '\\"')}" -ForceApplicationShutdown
''';

  final scriptFile = Directory.systemTemp
      .childFile('_install-msix.ps1')
    ..createSync()
    ..writeAsStringSync(psScript);

  try {
    final proc = await Process.start(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', scriptFile.path],
      mode: ProcessStartMode.inheritStderr,
    );

    final stdout = await proc.stdout.transform(utf8.decoder).join();
    final stderr = await proc.stderr.transform(utf8.decoder).join();
    final exit = await proc.exitCode;

    if (exit != 0) {
      if (stdout.contains('0x800B0109') || stderr.contains('0x800B0109')) {
        stderr = 'Certificate not trusted. Please install dynaispace.cer first.';
      }
      return false;
    }

    return true;
  } finally {
    await scriptFile.delete();
  }
}

Future<bool> _isUserAdmin() async {
  try {
    final proc = await Process.start(
      'powershell',
      ['-NoProfile', '-Command', 'Test-Path HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System -ea 0'],
    );
    final output = await proc.stdout.transform(utf8.decoder).join();
    return output.trim() == 'True';
  } on ProcessException {
    return false;
  }
}

class StartProcess {
  final Process process;
  final Future<int> exitCode;
  final Future<void> completed;

  StartProcess(String executable, List<String> arguments, {String? verb})
      : process = Process.start(
          executable,
          arguments,
          mode: ProcessStartMode.normal,
        ) {
    exitCode = process.exitCode;
    completed = process.exitCode.then((_) {});
  }
}

extension on Directory {
  File childFile(String name) => File(join(path, name));
}
