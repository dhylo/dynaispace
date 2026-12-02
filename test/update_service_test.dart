import 'package:dynaispace/update_service.dart';
import 'package:dynaispace/version.dart';
import 'package:flutter_test/flutter_test.dart';

ReleaseNote note(String tag, {String body = 'catatan'}) => ReleaseNote(
  tag: tag,
  name: tag,
  body: body,
  htmlUrl: 'https://github.com/release/$tag',
  assetUrls: ['https://cdn/dynaispace-${tag.replaceAll('v', '')}.msix'],
);

void main() {
  group('versionNumber', () {
    test('abaikan suffix prerelease dan build metadata', () {
      expect(versionNumber('v0.5.3-alpha'), versionNumber('0.5.3'));
      expect(versionNumber('0.5.3-alpha+1'), 503);
      expect(versionNumber('v10.2.1'), 100201);
    });

    test('tag tanpa versi valid bernilai 0', () {
      expect(versionNumber('latest'), 0);
    });
  });

  group('lowerVersion', () {
    test('pakai versi tersimpan bila lebih lama', () {
      expect(lowerVersion('0.5.1', '0.5.3'), '0.5.1');
    });

    test('pakai versi terpasang bila prefs lebih baru atau kosong', () {
      expect(lowerVersion('0.6.0', '0.5.3'), '0.5.3');
      expect(lowerVersion(null, '0.5.3'), '0.5.3');
      expect(lowerVersion('', appVersion), appVersion);
    });
  });

  group('parseReleaseNotes', () {
    test('buang draft dan tag tanpa nomor versi', () {
      final parsed = parseReleaseNotes([
        {'tag_name': 'v0.5.2', 'body': 'A', 'draft': false, 'assets': []},
        {'tag_name': 'v0.5.3', 'body': 'B', 'draft': true, 'assets': []},
        {'tag_name': 'nightly', 'body': 'C', 'draft': false, 'assets': []},
      ]);
      expect(parsed.map((e) => e.tag), ['v0.5.2']);
    });
  });

  group('releasesSince', () {
    final releases = [note('v0.5.1'), note('v0.5.3'), note('v0.5.2')];

    test('hanya release lebih baru dari baseline, urut dari user ke terbaru', () {
      final result = releasesSince(releases, '0.5.1');
      expect(result.map((e) => e.tag), ['v0.5.2', 'v0.5.3']);
    });

    test('kosong bila user sudah di versi terbaru', () {
      expect(releasesSince(releases, '0.5.3'), isEmpty);
    });

    test('deteksi release lebih baru dari versi terpasang', () {
      expect(hasNewerVersion(releases, '0.5.1'), isTrue);
      expect(hasNewerVersion(releases, '0.5.3'), isFalse);
    });

    test('release terbaru dipilih berdasarkan nomor versi', () {
      expect(latestRelease(releases)?.tag, 'v0.5.3');
    });
  });

  group('downloadUrlFor', () {
    test('pilih aset .msix bila tersedia, else fallback html_url', () {
      final release = ReleaseNote(
        tag: 'v0.5.3',
        name: 'v0.5.3',
        body: '',
        htmlUrl: 'https://github.com/release/v0.5.3',
        assetUrls: ['https://cdn/readme.txt', 'https://cdn/app.msix'],
      );
      expect(downloadUrlFor(release).endsWith('.msix'), isTrue);
      expect(
        downloadUrlFor(
          ReleaseNote(
            tag: 'v0.5.3',
            name: 'v0.5.3',
            body: '',
            htmlUrl: 'https://github.com/release/v0.5.3',
            assetUrls: const [],
          ),
        ),
        'https://github.com/release/v0.5.3',
      );
    });
  });
}
