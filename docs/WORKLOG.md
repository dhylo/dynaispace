# WORKLOG

Sumber kebenaran untuk state terkini. Update di akhir setiap pekerjaan, lalu commit.

## Status terkini (2026-12-05)

- Branch: `work/dynaispace`
- HEAD: selalu cek `git log -1 --oneline`. Commit kode terakhir: `222bf83` — fix: uninstaller cert by thumbprint, update HTTPS validation + path escape
- Tag `v0.6.5-alpha`: **`64e3f70` (STALE)** — belum mencakup fix keamanan; perlu dipindah ke `222bf83`
- Versi: `0.6.5-alpha+1`, `msix_version: 0.6.5.1`
- Artifact (sudah rebuild setelah fix):
  - `build\windows\x64\runner\Release\dynaispace.msix`
  - `dynaispace-uninstall.exe`
- Release GitHub: **belum dibuat**
  - `gh` terinstall di `C:\Program Files\GitHub CLI\gh.exe` (tidak di PATH di shell agent)
  - Auth: `GITHUB_TOKEN` → dhylo
- Mismatch belum beres: `CHANGELOG.md` menyebut MSIX `0.6.5.0`, seharusnya `0.6.5.1`

## Langkah berikutnya

1. Samakan `CHANGELOG.md` ke `0.6.5.1`.
2. Pindahkan tag: `git tag -f v0.6.5-alpha 222bf83` lalu `git push -f origin v0.6.5-alpha`.
3. Buat release:
   ```
   & 'C:\Program Files\GitHub CLI\gh.exe' release create v0.6.5-alpha build\windows\x64\runner\Release\dynaispace.msix dynaispace-uninstall.exe --title "DynaiSpace v0.6.5-alpha" --notes-file CHANGELOG.md
   ```
4. Update bagian "Status terkini" di atas setelah selesai.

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
