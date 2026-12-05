// Layanan uninstall internal.
// Memakai PowerShell dengan capability runFullTrust (MSIX):
// hapus sertifikat, bersihkan file .cer, lalu hapus package terakhir.

import 'dart:io';

import 'l10n/app_strings.dart';

const String packageIdentity = 'com.dhyminho.dynaispace';
const String certThumbprint = '083ef188d66ae6201e18e583dd13cc78386d0870';

class UninstallResult {
  final bool certificateRemoved;
  final bool packageRemoved;

  const UninstallResult({
    required this.certificateRemoved,
    required this.packageRemoved,
  });

  bool get success => packageRemoved;
  bool get complete => packageRemoved && certificateRemoved;
}

/// Menjalankan uninstall tanpa interaksi.
/// 1. Hapus sertifikat dari LocalMachine\TrustedPeople (elevated)
/// 2. Bersihkan file .cer di Temp bila ada
/// 3. Hapus package MSIX terakhir (aplikasi akan tertutup)
Future<UninstallResult> runUninstaller({bool preserveData = true}) async {
  var certificateRemoved = true;

  try {
    // 1. Cek lalu hapus sertifikat
    final certCheckScript = '''
\$cert = Get-ChildItem -Path Cert:\LocalMachine\TrustedPeople | Where-Object { \$_.Thumbprint -eq '$certThumbprint' }
if (\$cert) { exit 0 } else { exit 1 }
''';

    final certCheck = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', certCheckScript],
    );

    if (certCheck.exitCode == 0) {
      final psCmd = '''
\$p = Start-Process -FilePath "certutil.exe" -ArgumentList @("-delstore", "TrustedPeople", "$certThumbprint") -Verb RunAs -Wait -PassThru
\$p.ExitCode
''';

      final elevProc = await Process.run(
        'powershell',
        ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psCmd],
      );

      if (elevProc.stdout.toString().trim() != '0') {
        stderr.writeln(tr('Sertifikat gagal dihapus'));
        certificateRemoved = false;
        // Tetap lanjut: package harus tetap bisa dihapus.
      }
    }

    // 2. Bersihkan file .cer sementara
    final tempCer = File('${Platform.environment['WINDIR']}\\Temp\\dynaispace-setup.cer');
    if (await tempCer.exists()) {
      await tempCer.delete();
    }

    // 3. Hapus package (terakhir — menutup aplikasi yang berjalan)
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
      stderr.writeln('${tr('Gagal menghapus aplikasi')}: ${proc.stderr}');
      return UninstallResult(
        certificateRemoved: certificateRemoved,
        packageRemoved: false,
      );
    }

    return UninstallResult(
      certificateRemoved: certificateRemoved,
      packageRemoved: true,
    );
  } on ProcessException catch (e) {
    stderr.writeln('${tr('Gagal menghapus aplikasi')}: $e');
    return UninstallResult(
      certificateRemoved: certificateRemoved,
      packageRemoved: false,
    );
  }
}
