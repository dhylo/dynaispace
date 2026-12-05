# AGENTS

## Aturan kerja
- Update `docs/WORKLOG.md` di akhir setiap pekerjaan, lalu commit bersama perubahan terkait.
- Sebelum mengklaim "selesai" atau "siap rilis", cek dulu: `git status`, `git rev-parse HEAD`, tag (`git rev-parse <tag>`), timestamp artifact, dan `gh auth status`.
- Jangan menganggap ringkasan compaction sebagai memori. Sumber kebenaran untuk state terkini adalah `docs/WORKLOG.md`.
- `gh` tidak ada di PATH. Panggil dengan path penuh: `C:\Program Files\GitHub CLI\gh.exe`.
- Dua sumber token: env `GITHUB_TOKEN` = fine-grained PAT (bisa baca/push, tapi **403 saat buat release**). Untuk operasi release, ambil token dari git credential helper (`git credential fill` untuk `host=github.com`, scope `repo`) lalu set ke `GH_TOKEN`. Jangan pernah print nilai token.

## Build
- MSIX: `flutter pub run msix:create --release`
- APK: `flutter build apk --release`
- Uninstaller: `dart compile exe installer/uninstall.dart -o dynaispace-uninstall.exe`
- Build ulang artifact setelah perubahan kode — jangan upload MSIX lama.
- **Jangan pakai `Set-Content` PowerShell untuk file Dart/MD yang punya karakter non-ASCII** (`·`, `°`, `×`, `—`): PowerShell menulis cp1252 dan merusak UTF-8. Pakai Python (`read_bytes`/`decode('utf-8')`/`encode('utf-8')`) atau `edit`/`write` tool.

## Release
- **Repo release yang dipakai updater: `dhylo/dynaispace-release`** (hardcoded di `lib/update_service.dart` dan `lib/ui/dynai_sidebar.dart`). `dhylo/dynaispace` adalah repo source — release di sana tidak terlihat aplikasi.
- Konvensi aset: `dynaispace-<versi>.msix`, `dynaispace-<versi>.apk`, plus `dynaispace.cer` dan `dynaispace-uninstall.exe`.
- Android `versionCode` berasal dari `+<n>` di `pubspec.yaml`. Tiap rilis harus naik (0.6.4 = 1, 0.6.5 = 2), kalau tidak update APK gagal.

## Dokumen terkait
- `docs/AGENTS.md` — detail stack, posisi TTD, layout, konvensi commit.
- `docs/WORKLOG.md` — status terkini + log pekerjaan.
