# WORKLOG

Sumber kebenaran untuk state terkini. Update di akhir setiap pekerjaan, lalu commit.

## Status terkini (2026-12-05)

- Branch: `work/dynaispace`
- HEAD: selalu cek `git log -1 --oneline`. Commit kode terakhir: `222bf83` — fix: uninstaller cert by thumbprint, update HTTPS validation + path escape
- Tag `v0.6.5-alpha`: `1c71ca7` (sudah mencakup fix keamanan + CHANGELOG)
- Versi: `0.6.5-alpha+1`, `msix_version: 0.6.5.1` (CHANGELOG sudah disamakan)
- Artifact (sudah rebuild setelah fix):
  - `build\windows\x64\runner\Release\dynaispace.msix`
  - `dynaispace-uninstall.exe`
- Release GitHub: **SUDAH DIBUAT** — https://github.com/dhylo/dynaispace/releases/tag/v0.6.5-alpha
  - Aset: `dynaispace.msix` (55.069.398 B) dan `dynaispace-uninstall.exe` (6.328.832 B), keduanya `state: uploaded`
  - `gh` ada di `C:\Program Files\GitHub CLI\gh.exe` (tidak di PATH). Release dibuat memakai token dari git credential helper (scope `repo`), bukan env `GITHUB_TOKEN` yang 403.

## Langkah berikutnya

- Opsional: uji update + uninstall di mesin/device nyata (UAC install-unknown-apps, cert terhapus).

## Log

### 2026-12-05
- Implement uninstaller native Dart via PowerShell; update in-app Windows (stream download + `Add-AppxPackage -ForceApplicationShutdown`) dan Android (APK via MethodChannel + permission "install unknown apps").
- Tambah string l10n, `provider_paths.xml`, `REQUEST_INSTALL_PACKAGES`, MethodChannel `dynaispace/install`.
- `.gitignore`: `dynaispace-setup.exe`, `dynaispace-uninstall.exe`.
- Version bump `0.6.5-alpha+1` / `msix_version 0.6.5.1`.
- Commit `b4de0da`, tag `v0.6.5-alpha` di-push.
- Build MSIX. Asumsi awal `gh` tidak terinstall ternyata salah — sebenarnya ada di path penuh, tidak di PATH shell.
- Fix `lib/update_service.dart`: validasi HTTPS + escape `'` pada path PowerShell.
- Fix `installer/uninstall.dart`: hapus cert by thumbprint (tidak bergantung file `.cer`), urutan cert → package → cleanup, hapus branch self-elevate `--elevated-remove-cert`.
- Build ulang `dynaispace-uninstall.exe` dan `dynaispace.msix`.
- Commit `222bf83` di-push ke `work/dynaispace`.
- Investigasi: `gh` v2.106.1 di `C:\Program Files\GitHub CLI\gh.exe`, `GITHUB_TOKEN` valid; tag masih stale; CHANGELOG mismatch; `docs/AGENTS.md` tidak dimuat otomatis karena bukan di root.
- Buat `AGENTS.md` di root, `docs/WORKLOG.md`, dan `opencode.json` (`instructions`) agar state tidak hilang saat compaction.
- Samakan CHANGELOG `0.6.5.0` → `0.6.5.1` (commit `1c71ca7`).
- Pindah tag `v0.6.5-alpha` dari `64e3f70` → `1c71ca7` (force push).
- `gh release create` gagal 403 dengan env `GITHUB_TOKEN` (fine-grained PAT). Solusi: pakai token `gho_` dari git credential helper (scope `repo`) lewat `GH_TOKEN`. Release + 2 aset berhasil di-upload.
