// Copyright 2026 DynaiSpace. All rights reserved.
// Menghapus package MSIX DynaiSpace, sertifikat, dan file sementara.

import 'dart:convert' show utf8;
import 'dart:io' show File, Platform, Process, ProcessException, stderr, stdin, stdout;

const certThumbprint = '083ef188d66ae6201e18e583dd13cc78386d0870';
const packageIdentity = 'com.dhyminho.dynaispace';

void main(List<String> args) async {
  final shouldRemoveData = await promptRemoveData();

  // Hapus sertifikat lebih dulu (butuh elevasi)
  var certificateRemoved = true;
  final certInstalled = await _checkCertificate(certThumbprint);
  if (certInstalled) {
    stdout.writeln('Sertifikat ditemukan. Menghapus...');
    certificateRemoved = await _removeCertificate(certThumbprint);
    if (!certificateRemoved) {
      stderr.writeln('Sertifikat gagal dihapus.');
    }
  }

  // Tetap hapus package walau sertifikat gagal
  final packageRemoved = await removeAppxPackage(shouldRemoveData);

  // Bersihkan file .cer sementara bila ada
  final cerFile = File('${Platform.environment['WINDIR']}\\Temp\\dynaispace-setup.cer');
  if (cerFile.existsSync()) {
    cerFile.deleteSync();
  }

  if (!packageRemoved) {
    stderr.writeln('Gagal menghapus aplikasi.');
    return;
  }
  if (!certificateRemoved) {
    stdout.writeln('Aplikasi dihapus, tetapi sertifikat gagal dihapus.');
    return;
  }
  stdout.writeln('DynaiSpace berhasil di-uninstall.');
}

Future<bool> promptRemoveData() async {
  stdout.write('Hapus data aplikasi? [y/N]: ');
  final input = stdin.readLineSync()?.trim().toLowerCase();
  return input == 'y';
}

Future<bool> removeAppxPackage(bool removeData) async {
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
    stderr.writeln('Gagal menghapus package: ${proc.stderr}');
    return false;
  }
  return true;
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

Future<bool> _removeCertificate(String thumbprint) async {
  // Hapus langsung berdasarkan thumbprint memakai certutil
  final psCmd = '''
\$p = Start-Process -FilePath "certutil" -ArgumentList @("-delstore", "-f", "TrustedPeople", "$thumbprint") -Verb RunAs -Wait -PassThru
\$p.ExitCode
''';
  final proc = await Process.run(
    'powershell',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', psCmd],
  );
  final out = proc.stdout.toString().trim();
  return out == '0';
}
