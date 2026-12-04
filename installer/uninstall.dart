// Copyright 2026 DynaiSpace. All rights reserved.
// Uninstalls dynaispace MSIX, removes certificate, and cleans up temp files.

import 'dart:convert' show utf8;
import 'dart:io' show exit, File, Platform, Process, ProcessException, stderr, stdin, stdout;

const certThumbprint = '083ef188d66ae6201e18e583dd13cc78386d0870';
const packageIdentity = 'com.dhyminho.dynaispace';

void main(List<String> args) async {

  // If launched with --elevated-remove-cert <cerPath>, only remove cert and exit.
  if (args.length == 2 && args[0] == '--elevated-remove-cert') {
    final cerFile = File(args[1]);
    if (!cerFile.existsSync()) exit(1);

    final proc = await Process.run(
      'certutil',
      ['-delstore', '-f', 'TrustedPeople', cerFile.path],
    );
    exit(proc.exitCode == 0 ? 0 : 1);
  }

  final shouldRemoveData = await promptRemoveData();
  await removeAppxPackage(shouldRemoveData);

  final cerFile = File('${Platform.environment['WINDIR']}\\Temp\\dynaispace-setup.cer');
  if (cerFile.existsSync()) {
    final certInstalled = await _checkCertificate(certThumbprint);
    if (certInstalled) {
      stdout.writeln('Certificate found. Removing...');
      if (await _removeCertificate(Platform.resolvedExecutable, cerFile.path)) {
        stdout.writeln('Certificate removed successfully.');
      } else {
        stderr.writeln('Certificate removal failed.');
      }
    }
    cerFile.deleteSync();
  }

  stdout.writeln('DynaiSpace uninstalled successfully.');
}

Future<bool> promptRemoveData() async {
  stdout.write('Remove app data? [y/N]: ');
  final input = stdin.readLineSync()?.trim().toLowerCase();
  return input == 'y';
}

Future<void> removeAppxPackage(bool removeData) async {
  final command = removeData ? 'Remove-AppxPackage' : 'Remove-AppxPackage -PreserveApplicationData';
  final script = '''
\$pkg = Get-AppxPackage -Name '${packageIdentity}'
if (\$pkg) {
  \$pkg | $command
}
''';
  final proc = await Process.run(
    'powershell',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script],
  );

  if (proc.exitCode != 0) {
    stderr.write('Error removing package: ${proc.stderr}\n');
  }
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

    return output.toLowerCase().contains(thumbprint.toLowerCase());
  } on ProcessException {
    return false;
  }
}

Future<bool> _removeCertificate(String exePath, String cerPath) async {
  final escapedExe = exePath.replaceAll('"', '\"\"');
  final escapedCer = cerPath.replaceAll('"', '\"\"');
  final psCmd = '''
\$p = Start-Process -FilePath "$escapedExe" -ArgumentList @("--elevated-remove-cert", "$escapedCer") -Verb RunAs -Wait -PassThru
\$p.ExitCode
''';
  final proc = await Process.run(
    'powershell',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psCmd],
  );
  final out = proc.stdout.toString().trim();
  return out == '0';
}
