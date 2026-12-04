// Uninstall helper service.
// Uses PowerShell with runFullTrust capability (MSIX) to remove certificate then package.

import 'dart:io';

const String packageIdentity = 'com.dhyminho.dynaispace';
const String certThumbprint = '083ef188d66ae6201e18e583dd13cc78386d0870';

/// Runs uninstall non-interactively.
/// 1. Remove cert from LocalMachine\TrustedPeople (elevated)
/// 2. Cleanup temp .cer file if present
/// 3. Remove MSIX package (last)
Future<bool> runUninstaller({bool preserveData = true}) async {
  try {
    // 1. Remove certificate from LocalMachine\TrustedPeople (elevated)
    final certCheckScript = '''
\$cert = Get-ChildItem -Path Cert:\LocalMachine\TrustedPeople | Where-Object { \$_.Thumbprint -eq '$certThumbprint' }
if (\$cert) { exit 0 } else { exit 1 }
''';

    final certCheck = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', certCheckScript],
    );

    if (certCheck.exitCode == 0) {
      // Certificate exists, remove it with elevation (certutil direct)
      final psCmd = '''
\$p = Start-Process -FilePath "certutil.exe" -ArgumentList @("-delstore", "TrustedPeople", "$certThumbprint") -Verb RunAs -Wait -PassThru
\$p.ExitCode
''';

      final elevProc = await Process.run(
        'powershell',
        ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psCmd],
      );

      if (elevProc.stdout.toString().trim() != '0') {
        stderr.write('Certificate removal failed.\n');
        return false;
      }
    }

    // 2. Cleanup temp cer file if present
    final tempCer = File('${Platform.environment['WINDIR']}\\Temp\\dynaispace-setup.cer');
    if (await tempCer.exists()) {
      await tempCer.delete();
    }

    // 3. Remove MSIX package (last — this kills the running app)
    final preserveArg = preserveData ? '-PreserveApplicationData' : '';
    final removeScript = '''
\$pkg = Get-AppxPackage -Name '$packageIdentity'
if (\$pkg) {
  \$pkg | Remove-AppxPackage $preserveArg
}
''';

    final proc = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', removeScript],
    );

    if (proc.exitCode != 0) {
      stderr.write('Error removing package: ${proc.stderr}\n');
      return false;
    }

    return true;
  } on ProcessException {
    return false;
  }
}