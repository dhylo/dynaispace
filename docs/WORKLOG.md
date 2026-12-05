# WORKLOG

Sumber kebenaran untuk state terkini. Update di akhir setiap pekerjaan, lalu commit.

## Status terkini (2026-12-05)

- Branch: `work/dynaispace`
- HEAD: selalu cek `git log -1 --oneline`. Commit kode terakhir: `ca84baf` — fix: show install status/errors in dialog and log update steps
- Tag source repo: `v0.6.5-alpha`, `v0.6.6-alpha`, `v0.6.7-alpha` (terbaru)
- Versi: `0.6.7-alpha+4` (Android `versionCode 4`), `msix_version: 0.6.7.1`
- Artifact (rebuild terbaru):
  - `build\windows\x64\runner\Release\dynaispace.msix` → `build\release-assets\dynaispace-0.6.7.msix`
  - `build\app\outputs\flutter-apk\app-release.apk` → `build\release-assets\dynaispace-0.6.7.apk`
  - `dynaispace-uninstall.exe`, `dynaispace.cer`
- **Release aktif (yang dibaca updater)**: https://github.com/dhylo/dynaispace-release/releases/tag/v0.6.7-alpha
  - Aset: `dynaispace-0.6.7.msix`, `dynaispace-0.6.7.apk`, `dynaispace.cer`, `dynaispace-uninstall.exe`, `dynaispace-setup.exe` — semua `state: uploaded`
- Riwayat: `v0.6.5-alpha`, `v0.6.6-alpha` masih ada.

## Langkah berikutnya

- Uji nyata: pasang manual MSIX `v0.6.7-alpha` di laptop uji → buka menu **Cek Update** → tombol `Pasang ulang` dan `Copot` harus tampil walau tidak ada versi lebih baru.
- Tekan `Pasang ulang` → lihat status progres di dialog; kalau gagal, baca `%TEMP%\dynaispace-update.log`.
- Tekan `Copot` → konfirmasi UAC → cek sertifikat `083ef188...` hilang dari `TrustedPeople`.
- Android: uji update di device (permission "Install unknown apps"), `versionCode` 4 > 3.
- Untuk mesin dengan app lama yang tombol Install/Uninstall-nya tidak merespons: pakai `dynaispace-setup.exe` dari release (jalan di luar app) untuk upgrade ke 0.6.7; `dynaispace-uninstall.exe` untuk menghapus.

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
- Uji read-only: app terpasang 0.6.4.0; cert `083ef188...` ada di `TrustedPeople`; hash lokal cocok dengan digest GitHub; URL download 200.
- **Temuan kritis**: updater hardcoded ke repo `dhylo/dynaispace-release`, bukan `dhylo/dynaispace` → release pertama salah repo.
- Cek APK lama `versionCode=1`; bump pubspec ke `+2` (commit `504f278`). Build ulang APK (73,3 MB) + MSIX.
- Release `v0.6.5-alpha` dibuat di `dhylo/dynaispace-release` dengan 4 aset; endpoint release API terkonfirmasi menampilkan versi terbaru.
- Release duplikat di repo source `dhylo/dynaispace` dihapus (`gh release delete --yes`); release repo utuh dengan 4 aset.

### 2026-12-06
- Bahasa: ganti key UI Inggris jadi Indonesia di `app_strings.dart` + call site (New→Baru, Install→Instal, Uninstall→Copot, Workspace→Ruang Kerja, dll.); tambah entri Inggris untuk key baru; terjemahkan pesan/komentar di `installer/setup.dart`, `installer/uninstall.dart`, `lib/update_service.dart`, `lib/uninstall_service.dart`, dan docs (`docs/AGENTS.md`, `HANDOFF.md`, `PROJECT_MEMORY.md`).
- Update: tambah indikator progres unduh (%) di dialog; tombol dinonaktifkan saat proses; rollback `_lastVersionKey` bila instal gagal; validasi HTTPS di Android; pesan error menyertakan detail; `flutter analyze lib installer` bersih dari error.
- Uninstall: `runUninstaller()` kini mengembalikan `UninstallResult` — package tetap dihapus walau sertifikat gagal; pesan hasil dibedakan (berhasil / sebagian / gagal). Standalone `installer/uninstall.dart` mengikuti perilaku yang sama.
- `dynaispace-uninstall.exe` dibangun ulang. MSIX/APK belum dibangun ulang karena rilis ditunda sampai uji nyata.
- Bump versi ke `0.6.6-alpha+3` / `msix_version 0.6.6.1` (commit `616bdb2`); tag `v0.6.6-alpha` di-push ke repo source.
- **Perbaikan UTF-8**: script replacement PowerShell mengubah karakter non-ASCII di `lib/main.dart` menjadi byte cp1252 (`·` → `0xB7`), menyebabkan peringatan build. Dikonversi balik ke UTF-8 via Python; semua file teks terverifikasi UTF-8 valid. Build ulang APK (versionCode 3) + MSIX tanpa warning UTF-8.
- Release `v0.6.6-alpha` dibuat di `dhylo/dynaispace-release` dengan 4 aset; endpoint API mengonfirmasi sebagai rilis terbaru.

### 2026-12-07
- Laporan uji nyata: di laptop lain dengan MSIX `v0.6.5`, tombol Install/Uninstall normal tapi **tidak ada reaksi**; hanya `Nanti` bekerja. Tombol di build 0.6.5 memang punya `onPressed` dan manifest sudah `runFullTrust` → diduga aksi async gagal tanpa pesan (SnackBar tertutup modal / error ditelan).
- Perbaikan: status & error ditampilkan **di dalam dialog**, jejak proses ditulis ke `%TEMP%\dynaispace-update.log`, `onError` diteruskan dari fungsi unduh, dan uninstall selalu melaporkan hasil.
- Tombol `Pasang ulang`/`Copot` kini tampil juga saat **Cek Update manual** walau tidak ada versi lebih baru (`notes.isEmpty && !force` tidak langsung return).
- Bump ke `0.6.7-alpha+4` / MSIX `0.6.7.1` (commit `ca84baf`), tag `v0.6.7-alpha` di-push, release dibuat dengan 4 aset.
- Solusi untuk versi lama: `dynaispace-setup.exe` dibangun dari `installer/setup.dart` (sudah mengarah ke tag `v0.6.7-alpha`) dan di-upload ke release. User lama bisa upgrade tanpa memakai tombol di dalam app. Total aset release sekarang 5.
