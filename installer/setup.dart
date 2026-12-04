// Copyright 2026 DynaiSpace. All rights reserved.
// Installs dynaispace MSIX and adds required certificate if missing.

import 'dart:convert';
import 'dart:io';

void main(List<String> args) async {
  const certThumbprint = '083ef188d66ae6201e18e583dd13cc78386d0870';
  const repo = 'dhylo/dynaispace-release';
  const releaseName = 'v0.6.5-alpha';
  const cerName = 'dynaispace.cer';

  // If launched with --elevated-cert <cerPath>, only install cert and exit.
  if (args.length == 2 && args[0] == '--elevated-cert') {
    final cerFile = File(args[1]);
    if (!cerFile.existsSync()) exit(1);

    final proc = await Process.run(
      'certutil',
      ['-addstore', '-f', 'TrustedPeople', cerFile.path],
    );
    exit(proc.exitCode == 0 ? 0 : 1);
  }

  final tempDir = Directory.systemTemp.createTempSync('dynaispace-setup-');
  stdout.writeln('DynaiSpace Installer');
  stdout.write('Checking GitHub release... ');

  final release = await _getLatestRelease(repo, releaseName);
  if (release == null) {
    stderr.writeln('Failed to fetch release info.');
    tempDir.deleteSync(recursive: true);
    exit(1);
  }

  final assets = release['assets'] as List;
  final msixAsset = assets.firstWhere(
    (a) => (a as Map)['name'].toString().endsWith('.msix'),
    orElse: () => throw Exception('MSIX asset not found'),
  );
  final cerAsset = assets.firstWhere(
    (a) => (a as Map)['name'].toString() == cerName,
    orElse: () => throw Exception('CER asset not found'),
  );

  stdout.writeln('OK');
  stdout.write('Downloading ${msixAsset['name']}... ');

  final msixPath = await _download(tempDir, msixAsset);
  stdout.writeln('${msixPath.lengthSync()} bytes');

  stdout.write('Downloading ${cerAsset['name']}... ');

  final cerPath = await _download(tempDir, cerAsset);
  stdout.writeln('${cerPath.lengthSync()} bytes');

  // Copy .cer to a shared, admin-accessible location before elevation.
  // %TEMP% differs between the invoking user and the UAC admin account.
  final sharedCerPath = File('${Platform.environment['WINDIR']}\\Temp\\dynaispace-setup.cer');
  await cerPath.copy(sharedCerPath.path);

  stdout.write('Checking certificate... ');

  final certInstalled = await _checkCertificate(certThumbprint);
  if (!certInstalled) {
    stdout.writeln('MISSING');
    stdout.writeln('Certificate required for sideloading. Installing...');

    if (await _installCertificate(Platform.resolvedExecutable, sharedCerPath.path)) {
      // Re-verify after installation
      if (await _checkCertificate(certThumbprint)) {
        stdout.writeln('Certificate installed successfully.');
      } else {
        stderr.writeln('Certificate installed but thumbprint mismatch.');
        sharedCerPath.deleteSync();
        tempDir.deleteSync(recursive: true);
        exit(1);
      }
    } else {
      stderr.writeln('Certificate installation failed.');
      sharedCerPath.deleteSync();
      tempDir.deleteSync(recursive: true);
      exit(1);
    }
    sharedCerPath.deleteSync();
  } else {
    stdout.writeln('OK');
    sharedCerPath.deleteSync();
  }

  stdout.write('Installing ${msixPath.path.split('\\').last}... ');

  if (await _installMsix(msixPath)) {
    stdout.writeln('SUCCESS');
  } else {
    stderr.writeln('Installation failed.');
    tempDir.deleteSync(recursive: true);
    exit(1);
  }

  tempDir.deleteSync(recursive: true);
  stdout.writeln('DynaiSpace installed successfully.');
}

Future<Map<String, dynamic>?> _getLatestRelease(
  String repo,
  String tagName,
) async {
  final url = Uri.parse('https://api.github.com/repos/$repo/releases/tags/$tagName');
  final client = HttpClient();
  final request = await client.getUrl(url);
  request.headers.add('User-Agent', 'DynaiSpace-Setup/1.0');

  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  client.close();

  if (response.statusCode != 200) {
    return null;
  }

  return jsonDecode(body) as Map<String, dynamic>;
}

Future<File> _download(Directory dir, Map<String, dynamic> asset) async {
  final url = Uri.parse(asset['browser_download_url'] as String);
  final filename = asset['name'] as String;
  final filePath = File('${dir.path}\\$filename');

  final client = HttpClient();
  final request = await client.getUrl(url);
  request.headers.add('User-Agent', 'DynaiSpace-Setup/1.0');

  final response = await request.close();
  if (response.statusCode != 200) {
    throw Exception('Download failed: ${response.statusCode}');
  }

  final bytes = <int>[];
  await for (final chunk in response) {
    bytes.addAll(chunk);
  }
  await filePath.writeAsBytes(bytes);

  client.close();
  return filePath;
}

Future<bool> _checkCertificate(String thumbprint) async {
  try {
    final proc = await Process.start(
      'certutil',
      ['-store', 'TrustedPeople'],
    );

    final output = await proc.stdout.transform(utf8.decoder).join();
    await proc.stderr.transform(utf8.decoder).join();
    await proc.exitCode;

    return output.toLowerCase().contains(thumbprint);
  } on ProcessException {
    return false;
  }
}

Future<bool> _installCertificate(String exePath, String cerPath) async {
  // Re-launch self as elevated with --elevated-cert flag.
  // Parent waits for child to finish before continuing.
  final escapedExe = exePath.replaceAll('"', '\"\"');
  final escapedCer = cerPath.replaceAll('"', '\"\"');
  final psCmd = '\$p = Start-Process -FilePath "' + escapedExe + '" -ArgumentList @("--elevated-cert", "' + escapedCer + '") -Verb RunAs -Wait -PassThru; \$p.ExitCode';
  final proc = await Process.run(
    'powershell',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psCmd],
  );
  // ExitCode from the elevated child process
  final out = proc.stdout.toString().trim();
  return out == '0';
}

Future<bool> _installMsix(File msixPath) async {
  final path = msixPath.path.replaceAll('"', '\\"');
  final script = '''
Add-AppxPackage -Path "$path" -ForceApplicationShutdown
''';
  final scriptFile = File('${Directory.systemTemp.path}\\_install-msix.ps1');
  await scriptFile.writeAsString(script);

  try {
    final proc = await Process.start(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', scriptFile.path],
    );
    final stdout = await proc.stdout.transform(utf8.decoder).join();
    final stderr = await proc.stderr.transform(utf8.decoder).join();
    final exit = await proc.exitCode;

    if (exit != 0) {
      if (stdout.contains('0x800B0109') || stderr.contains('0x800B0109')) {
        print('Certificate not trusted. Please install dynaispace.cer first.');
      }
      return false;
    }

    return true;
  } finally {
    scriptFile.deleteSync();
  }
}
