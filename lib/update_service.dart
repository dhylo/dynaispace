import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'l10n/app_strings.dart';
import 'version.dart';
import 'platform_check.dart';
import 'uninstall_service.dart';

const _releasesUrl =
    'https://api.github.com/repos/dhylo/dynaispace-release/releases?per_page=20';
const _lastVersionKey = 'update.lastVersion';

int versionNumber(String value) {
  final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(value);
  if (match == null) return 0;
  return int.parse(match.group(1)!) * 10000 +
      int.parse(match.group(2)!) * 100 +
      int.parse(match.group(3)!);
}

String lowerVersion(String? saved, String installed) {
  if (saved == null || saved.trim().isEmpty) return installed;
  return versionNumber(saved) < versionNumber(installed) ? saved : installed;
}

class ReleaseNote {
  final String tag;
  final String name;
  final String body;
  final String htmlUrl;
  final List<String> assetUrls;

  ReleaseNote({
    required this.tag,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.assetUrls,
  });

  factory ReleaseNote.fromJson(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((asset) => asset['browser_download_url']?.toString() ?? '')
        .where((url) => url.isNotEmpty)
        .toList();
    return ReleaseNote(
      tag: json['tag_name']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      body: json['body']?.toString().trim() ?? '',
      htmlUrl: json['html_url']?.toString() ?? '',
      assetUrls: assets,
    );
  }
}

List<ReleaseNote> parseReleaseNotes(List<dynamic> raw) {
  final result = <ReleaseNote>[];
  for (final entry in raw) {
    if (entry is! Map<String, dynamic>) continue;
    if (entry['draft'] == true) continue;
    final note = ReleaseNote.fromJson(entry);
    if (versionNumber(note.tag) == 0) continue;
    result.add(note);
  }
  return result;
}

List<ReleaseNote> releasesSince(List<ReleaseNote> releases, String baseline) {
  final base = versionNumber(baseline);
  final result = releases
      .where((release) => versionNumber(release.tag) > base)
      .toList();
  result.sort((a, b) => versionNumber(a.tag).compareTo(versionNumber(b.tag)));
  return result;
}

bool hasNewerVersion(List<ReleaseNote> releases, String installed) {
  final current = versionNumber(installed);
  return releases.any((release) => versionNumber(release.tag) > current);
}

ReleaseNote? latestRelease(List<ReleaseNote> releases) {
  if (releases.isEmpty) return null;
  final sorted = [...releases]
    ..sort((a, b) => versionNumber(b.tag).compareTo(versionNumber(a.tag)));
  return sorted.first;
}

String downloadUrlFor(ReleaseNote? release) {
  if (release == null) return '';
  final ext = Platform.isAndroid ? '.apk' : '.msix';
  for (final url in release.assetUrls) {
    if (url.toLowerCase().endsWith(ext)) return url;
  }
  return '';
}

bool _updateChecked = false;

/// Tulis jejak proses ke file agar kegagalan bisa dibaca meski UI diam.
Future<void> _logUpdate(String message) async {
  try {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}dynaispace-update.log',
    );
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} $message\n',
      mode: FileMode.append,
    );
  } catch (_) {
    // Logging tidak boleh menggagalkan proses utama.
  }
}

Future<void> checkForUpdate(BuildContext context, {bool force = false}) async {
  if (!Platform.isWindows && !Platform.isAndroid) return;
  if (_updateChecked && !force) return;
  _updateChecked = true;

  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_lastVersionKey);
    final baseline = lowerVersion(saved, appVersion);

    final response = await http
        .get(
          Uri.parse(_releasesUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'dynaispace/$appVersion',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return;

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return;

    final releases = parseReleaseNotes(decoded);
    final notes = releasesSince(releases, baseline);
    if (notes.isEmpty && !force) return;
    if (!context.mounted) return;

    final newer = hasNewerVersion(releases, appVersion);
    final latest = latestRelease(releases);
    final openUrl = downloadUrlFor(latest);
    if (newer && openUrl.isEmpty) return;

    var busy = false;
    var progress = 0.0;
    var status = '';
    var error = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
        title: Text(
          newer
              ? '${tr('Update tersedia')}: ${latest?.tag ?? ''}'
              : '${tr('Apa yang baru')}: $appVersion',
        ),
        content: SizedBox(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${tr('Pembaruan sejak versi')}: $baseline · ${tr('Versi terpasang')}: $appVersion',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  for (final note in notes) ...[
                    Text(
                      note.tag,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Theme.of(ctx).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      note.body.isEmpty
                          ? tr(
                              'Versi baru sudah dirilis. Unduh dan install untuk memperbarui aplikasi.',
                            )
                          : note.body,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (status.isNotEmpty || error.isNotEmpty) ...[
                    Text(
                      status,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.primary),
                    ),
                    if (error.isNotEmpty)
                      Text(
                        error,
                        style: const TextStyle(color: Colors.red),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(ctx),
            child: Text(newer ? tr('Nanti') : tr('Tutup')),
          ),
          if (openUrl.isNotEmpty) ...[
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        status = tr('Menyiapkan unduhan...');
                        error = '';
                      });
                      await _logUpdate('Instal dimulai: $openUrl');
                      final release = latest;
                      if (release == null) return;
                      final previous = prefs.getString(_lastVersionKey);
                      // Simpan sebelum instal: aplikasi akan ditutup saat MSIX dipasang.
                      await prefs.setString(_lastVersionKey, release.tag);
                      if (!ctx.mounted) return;
                      final ok = isWindows
                          ? await _downloadAndInstallWindows(
                              ctx,
                              release,
                              openUrl,
                              onProgress: (v) => setState(() {
                                progress = v;
                                status = '${tr('Mengunduh')} ${(v * 100).toInt()}%';
                              }),
                              onError: (message) => setState(() {
                                error = message;
                                status = '';
                              }),
                            )
                          : await _downloadAndInstallAndroid(
                              ctx,
                              release,
                              openUrl,
                              onProgress: (v) => setState(() {
                                progress = v;
                                status = '${tr('Mengunduh')} ${(v * 100).toInt()}%';
                              }),
                              onError: (message) => setState(() {
                                error = message;
                                status = '';
                              }),
                            );
                      // Kalau gagal, kembalikan versi agar update ditawarkan lagi.
                      if (!ok) {
                        if (previous == null) {
                          await prefs.remove(_lastVersionKey);
                        } else {
                          await prefs.setString(_lastVersionKey, previous);
                        }
                      }
                      if (!ctx.mounted) return;
                      setState(() {
                        busy = false;
                        status = '';
                        if (!ok) error = tr('Gagal menginstall update');
                      });
                      if (ok) Navigator.pop(ctx);
                    },
              child: Text(
                progress > 0 && progress < 1
                    ? '${tr('Mengunduh')} ${(progress * 100).toInt()}%'
                    : newer
                        ? tr('Instal')
                        : tr('Pasang ulang'),
              ),
            ),
            if (isWindows)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() {
                          busy = true;
                          status = tr('Menghapus aplikasi...');
                          error = '';
                        });
                        final result =
                            await runUninstaller(preserveData: true);
                        await _logUpdate(
                          'Uninstall: package=${result.packageRemoved}, '
                          'sertifikat=${result.certificateRemoved}',
                        );
                        if (!ctx.mounted) return;
                        final message = !result.success
                            ? tr('Gagal menghapus aplikasi')
                            : result.complete
                                ? tr('DynaiSpace berhasil di-uninstall')
                                : tr(
                                    'Aplikasi dihapus, sertifikat gagal dihapus',
                                  );
                        setState(() {
                          busy = false;
                          status = message;
                          if (!result.success) error = message;
                        });
                      },
                child: Text(tr('Copot')),
              ),
          ],
        ],
      ),
      ),
    );
  } catch (e) {
    debugPrint('Gagal mengecek update: $e');
  }
}

Future<bool> _downloadAndInstallWindows(
  BuildContext context,
  ReleaseNote release,
  String downloadUrl, {
  void Function(double)? onProgress,
  void Function(String)? onError,
}) async {
  try {
    await _logUpdate('Mulai unduh MSIX: $downloadUrl');
    final dir = Directory.systemTemp;
    final fileName = 'dynaispace-${release.tag}.msix';
    final filePath = path.join(dir.path, fileName);

    // Hanya izinkan unduhan HTTPS
    if (!downloadUrl.startsWith('https://')) {
      throw Exception(tr('Hanya unduhan HTTPS yang diizinkan'));
    }

    final request = http.Request('GET', Uri.parse(downloadUrl));
    request.headers['Accept'] = 'application/octet-stream';

    final client = http.Client();
    final response = await client.send(request);

    if (response.statusCode != 200) {
      client.close();
      throw Exception('${tr('Unduh gagal')}: ${response.statusCode}');
    }

    final total = response.contentLength ?? 0;
    var received = 0;
    final file = File(filePath);
    final sink = file.openWrite();

    await for (final bytes in response.stream) {
      sink.add(bytes);
      received += bytes.length;
      if (total > 0) {
        onProgress?.call((received / total).clamp(0.0, 1.0));
      }
    }

    await sink.close();
    client.close();
    onProgress?.call(1.0);
    await _logUpdate('Unduh MSIX selesai: $received byte → $filePath');

    // Pasang MSIX lewat PowerShell; aplikasi ditutup saat pemasangan.
    final escapedPath = filePath.replaceAll("'", "''");
    final script = "Add-AppxPackage -Path '$escapedPath' -ForceApplicationShutdown";
    final proc = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script],
    );

    await _logUpdate(
      'PowerShell Add-AppxPackage exit=${proc.exitCode}, '
      'stderr=${proc.stderr.toString().trim()}',
    );
    if (proc.exitCode != 0) {
      final detail = proc.stderr.toString().trim();
      debugPrint('Gagal memasang MSIX: $detail');
      final message = '${tr('Gagal menginstall update')}: $detail';
      onError?.call(message);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 6),
          ),
        );
      }
      return false;
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Update berhasil diinstall')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
    return true;
  } catch (e) {
    debugPrint('Pemasangan Windows gagal: $e');
    await _logUpdate('Pemasangan Windows gagal: $e');
    final message = '${tr('Gagal menginstall update')}: $e';
    onError?.call(message);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 6),
        ),
      );
    }
    return false;
  }
}

Future<bool> _downloadAndInstallAndroid(
  BuildContext context,
  ReleaseNote release,
  String downloadUrl, {
  void Function(double)? onProgress,
  void Function(String)? onError,
}) async {
  try {
    const channel = MethodChannel('dynaispace/install');

    // Cek izin lebih dulu
    final canInstall = await channel.invokeMethod<bool>('canInstallPackages');
    if (canInstall != true) {
      if (!context.mounted) return false;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Izinkan instal aplikasi')),
          content: Text(
            tr(
              'DynaiSpace perlu izin untuk menginstal update dari sumber tidak dikenal. Buka pengaturan untuk memberikan izin?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Buka pengaturan')),
            ),
          ],
        ),
      );
      if (proceed != true) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(tr('Instalasi dibatalkan')),
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return false;
      }
      await channel.invokeMethod('openInstallSettings');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Buka pengaturan, aktifkan izin, lalu ulangi update')),
            duration: const Duration(seconds: 6),
          ),
        );
      }
      return false;
    }

    if (!downloadUrl.startsWith('https://')) {
      throw Exception(tr('Hanya unduhan HTTPS yang diizinkan'));
    }

    // Pakai direktori cache — sesuai cache-path di FileProvider
    final dir = await getTemporaryDirectory();
    final fileName = 'dynaispace-${release.tag}.apk';
    final filePath = path.join(dir.path, fileName);

    final request = http.Request('GET', Uri.parse(downloadUrl));
    request.headers['Accept'] = 'application/vnd.android.package-archive';

    final client = http.Client();
    final response = await client.send(request);

    if (response.statusCode != 200) {
      client.close();
      throw Exception('${tr('Unduh gagal')}: ${response.statusCode}');
    }

    final total = response.contentLength ?? 0;
    var received = 0;
    final file = File(filePath);
    final sink = file.openWrite();

    await for (final bytes in response.stream) {
      sink.add(bytes);
      received += bytes.length;
      if (total > 0) {
        onProgress?.call((received / total).clamp(0.0, 1.0));
      }
    }

    await sink.close();
    client.close();
    onProgress?.call(1.0);

    // Panggil pemasang APK lewat MethodChannel
    final installResult = await channel.invokeMethod<bool>('installApk', {'path': filePath});

    if (installResult == true) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Pemasang APK dibuka')),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return true;
    }

    await _logUpdate('Gagal membuka installer APK');
    onError?.call(tr('Gagal membuka installer'));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Gagal membuka installer')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
    return false;
  } catch (e) {
    debugPrint('Pemasangan Android gagal: $e');
    await _logUpdate('Pemasangan Android gagal: $e');
    final message = '${tr('Gagal menginstall update')}: $e';
    onError?.call(message);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 6),
        ),
      );
    }
    return false;
  }
}