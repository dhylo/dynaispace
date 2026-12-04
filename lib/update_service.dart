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
    if (notes.isEmpty) return;
    if (!context.mounted) return;

    final newer = hasNewerVersion(releases, appVersion);
    final latest = latestRelease(releases);
    final openUrl = downloadUrlFor(latest);
    if (newer && openUrl.isEmpty) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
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
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(newer ? tr('Nanti') : tr('Tutup')),
          ),
          if (newer) ...[
            FilledButton(
              onPressed: () async {
                // Save version before install — app will restart/close
                await prefs.setString(_lastVersionKey, latest!.tag);
                if (isWindows) {
                  await _downloadAndInstallWindows(ctx, latest!, openUrl);
                } else if (isAndroid) {
                  await _downloadAndInstallAndroid(ctx, latest!, openUrl);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(tr('Install')),
            ),
            if (isWindows)
              TextButton(
                onPressed: () async {
                  final uninstalled = await runUninstaller(preserveData: true);
                  if (uninstalled && ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(tr('DynaiSpace berhasil di-uninstall')),
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  }
                },
                child: Text(tr('Uninstall')),
              ),
          ],
        ],
      ),
    );
  } catch (e) {
    debugPrint('Update check failed: $e');
  }
}

Future<void> _downloadAndInstallWindows(
  BuildContext context,
  ReleaseNote release,
  String downloadUrl,
) async {
  try {
    final dir = Directory.systemTemp;
    final fileName = 'dynaispace-${release.tag}.msix';
    final filePath = path.join(dir.path, fileName);

    // Validate HTTPS only
    if (!downloadUrl.startsWith('https://')) {
      throw Exception('Only HTTPS downloads allowed');
    }

    final request = http.Request('GET', Uri.parse(downloadUrl));
    request.headers['Accept'] = 'application/octet-stream';

    final client = http.Client();
    final response = await client.send(request);

    if (response.statusCode != 200) {
      client.close();
      throw Exception('Download failed: ${response.statusCode}');
    }

    final file = File(filePath);
    final sink = file.openWrite();

    await for (final bytes in response.stream) {
      sink.add(bytes);
    }

    await sink.close();
    client.close();

    // Install MSIX via PowerShell with ForceApplicationShutdown
    final escapedPath = filePath.replaceAll("'", "''");
    final script = "Add-AppxPackage -Path '$escapedPath' -ForceApplicationShutdown";
    final proc = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script],
    );

    if (proc.exitCode != 0) {
      debugPrint('PowerShell failed: ${proc.stderr}');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Gagal menginstall update')),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Update berhasil diinstall')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  } catch (e) {
    debugPrint('Windows install failed: $e');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Gagal menginstall update')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }
}

Future<void> _downloadAndInstallAndroid(
  BuildContext context,
  ReleaseNote release,
  String downloadUrl,
) async {
  try {
    const channel = MethodChannel('dynaispace/install');

    // Check permission first
    final canInstall = await channel.invokeMethod<bool>('canInstallPackages');
    if (canInstall != true) {
      if (!context.mounted) return;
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
        return;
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
      return;
    }

    // Use cache directory — matches FileProvider cache-path
    final dir = await getTemporaryDirectory();
    final fileName = 'dynaispace-${release.tag}.apk';
    final filePath = path.join(dir.path, fileName);

    final request = http.Request('GET', Uri.parse(downloadUrl));
    request.headers['Accept'] = 'application/vnd.android.package-archive';

    final client = http.Client();
    final response = await client.send(request);

    if (response.statusCode != 200) {
      client.close();
      throw Exception('Download failed: ${response.statusCode}');
    }

    final file = File(filePath);
    final sink = file.openWrite();

    await for (final bytes in response.stream) {
      sink.add(bytes);
    }

    await sink.close();
    client.close();

    // Invoke Android installer via MethodChannel
    final installResult = await channel.invokeMethod<bool>('installApk', {'path': filePath});

    if (installResult == true) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Installer APK dibuka')),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Gagal membuka installer')),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  } catch (e) {
    debugPrint('Android install failed: $e');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Gagal menginstall update')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }
}