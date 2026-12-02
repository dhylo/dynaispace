import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n/app_strings.dart';
import 'version.dart';

const _releasesUrl =
    'https://api.github.com/repos/dhylo/dynaispace-release/releases?per_page=20';
const _lastVersionKey = 'update.lastVersion';

/// Nomor versi numerik dari tag seperti `v0.5.3-alpha+1`.
int versionNumber(String value) {
  final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(value);
  if (match == null) return 0;
  return int.parse(match.group(1)!) * 10000 +
      int.parse(match.group(2)!) * 100 +
      int.parse(match.group(3)!);
}

/// Batas bawah rentang log: versi tersimpan vs versi binary yang berjalan.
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

/// Release yang lebih baru dari [baseline], diurutkan dari versi user ke terbaru.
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
  return release.htmlUrl;
}

bool _updateChecked = false;

Future<void> checkForUpdate(BuildContext context, {bool force = false}) async {
  // Update checker dipakai build Windows (MSIX) dan Android (APK).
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
          if (newer)
            FilledButton(
              onPressed: () async {
                final launched = await launchUrl(
                  Uri.parse(openUrl),
                  mode: LaunchMode.externalApplication,
                );
                if (!launched && ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(tr('Gagal membuka halaman unduh')),
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(tr('Unduh')),
            ),
        ],
      ),
    );

    // Tandai sudah dilihat agar modal tidak muncul dua kali untuk versi ini.
    await prefs.setString(_lastVersionKey, appVersion);
  } catch (e) {
    // Offline / GitHub tidak merespon → diam untuk user, tapi tercatat di log.
    debugPrint('Update check failed: $e');
  }
}
