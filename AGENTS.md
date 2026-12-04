# AGENTS

## Aturan kerja
- Update `docs/WORKLOG.md` di akhir setiap pekerjaan, lalu commit bersama perubahan terkait.
- Sebelum mengklaim "selesai" atau "siap rilis", cek dulu: `git status`, `git rev-parse HEAD`, tag (`git rev-parse <tag>`), timestamp artifact, dan `gh auth status`.
- Jangan menganggap ringkasan compaction sebagai memori. Sumber kebenaran untuk state terkini adalah `docs/WORKLOG.md`.
- `gh` tidak ada di PATH. Panggil dengan path penuh: `C:\Program Files\GitHub CLI\gh.exe`.
- Dua sumber token: env `GITHUB_TOKEN` = fine-grained PAT (bisa baca/push, tapi **403 saat buat release**). Untuk operasi release, ambil token dari git credential helper (`git credential fill` untuk `host=github.com`, scope `repo`) lalu set ke `GH_TOKEN`. Jangan pernah print nilai token.

## Build
- MSIX: `flutter pub run msix:create --release`
- Uninstaller: `dart compile exe installer/uninstall.dart -o dynaispace-uninstall.exe`
- Build ulang artifact setelah perubahan kode — jangan upload MSIX lama.

## Dokumen terkait
- `docs/AGENTS.md` — detail stack, posisi TTD, layout, konvensi commit.
- `docs/WORKLOG.md` — status terkini + log pekerjaan.
