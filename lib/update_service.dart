import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'l10n/app_strings.dart';
import 'version.dart';

const _releasesUrl =
    'https://api.github.com/repos/dhylo/dynaispace-release/releases/latest';

int _versionNumber(String value) {
  final match = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(value);
  if (match == null) return 0;
  return int.parse(match.group(1)!) * 10000 +
      int.parse(match.group(2)!) * 100 +
      int.parse(match.group(3)!);
}

bool _updateChecked = false;

Future<void> checkForUpdate(BuildContext context, {bool force = false}) async {
  // Update checker dipakai build Windows (MSIX) dan Android (APK).
  if (!Platform.isWindows && !Platform.isAndroid) return;
  if (_updateChecked && !force) return;
  _updateChecked = true;

  try {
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
    if (decoded is! Map<String, dynamic>) return;

    final tag = decoded['tag_name']?.toString() ?? '';
    if (_versionNumber(tag) <= _versionNumber(appVersion)) return;

    final expectedExt = Platform.isAndroid ? '.apk' : '.msix';
    String? downloadUrl;
    for (final asset in (decoded['assets'] as List<dynamic>? ?? [])) {
      if (asset is! Map<String, dynamic>) continue;
      final name = asset['name']?.toString() ?? '';
      if (name.toLowerCase().endsWith(expectedExt)) {
        downloadUrl = asset['browser_download_url']?.toString();
        break;
      }
    }
    downloadUrl ??= decoded['html_url']?.toString();
    if (downloadUrl == null) return;

    if (!context.mounted) return;
    final notes = decoded['body']?.toString().trim() ?? '';
    final openUrl = downloadUrl;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('Update tersedia')}: $tag'),
        content: Text(
          notes.isEmpty
              ? tr('Versi baru sudah dirilis. Unduh dan install untuk memperbarui aplikasi.')
              : notes,
          maxLines: 8,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Nanti')),
          ),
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
  } catch (e) {
    // Offline / GitHub tidak merespon → diam untuk user, tapi tercatat di log.
    debugPrint('Update check failed: $e');
  }
}
