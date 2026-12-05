# PROJECT MEMORY

## Setup
- Working directory: `C:\dynaispace`
- Flutter 3.13.3, SDK ^3.13.3
- Dependencies: `pdf ^3.11.3`, `printing ^5.14.2`, `image ^4.2.0`
- Remote: `https://github.com/dhylo/dynaispace.git` (sebelumnya `LAPORAN-KEGIATAN`)
- Distribusi: `https://github.com/dhylo/dynaispace-release` (sebelumnya `tapas-release`)
- Branch: `main` (current: `work/dynaispace`)
- Package: `dynaispace`; Android/iOS identity `com.dhyminho.dynaispace`
- Windows binary: `dynaispace.exe` (`ProductName` tetap `lapbulterbul` demi data lama)
- Versi: `0.5.3-alpha+1` (MSIX `0.5.3.0`)
- Rilis: `v0.5.3-alpha+1` — aset `dynaispace-0.5.3.msix`, `dynaispace-0.5.3.apk`, `dynaispace.cer`
- Brand: **DynaiSpace** — “Everything works better together.” (`DynaiSpace-Brand-Handoff`)
- Bahasa UI: `id` / `en` via `AppStore.locale` + `lib/l10n/app_strings.dart`; PDF tetap Bahasa Indonesia.
- Data Windows: `ProductName = lapbulterbul` agar prefs/foto tetap di `AppData\Roaming\com.example\lapbulterbul\`.

- Catatan UI: SnackBar 10 detik + tombol Tutup/Buka (`showAppSnack`); thumbnail pakai `safeImageMemory` (validasi + errorBuilder); watermark canvas besar transparan di belakang kertas.

## File structure
- `lib/main.dart`: single-file app dengan all logic (Inspeksi + Evidence SLA)
- `pubspec.yaml`: versi alpha (`0.5.3-alpha+1`), `msix_config` DynaiSpace (`CN=dhyminho`, `com.dhyminho.dynaispace`), `file_picker ^10.3.0`
- `android/app/build.gradle.kts`: `compileSdk = 36`
- `CHANGELOG.md`: log rilis alpha
- `docs/`: memori proyek
- `OUTPUT CONTOH INSPEKSI BULANAN.pdf`: contoh output referensi inspeksi
- `OUTPUT CONTOH EVIDENCE SLA.pdf`: contoh output referensi Evidence SLA
- `devtools_options.yaml`: config tooling (committed)

## Evidence SLA Bulanan (v0.4.0-alpha)
- Model: `SlaEvidence` (`id`, `bulan`, `lokasi`, `List<SlaPoint> points`) → `SlaPoint` (`judul`, `lokasi`, `fotos`, `noActivity`).
- `AppStore.slaEvidences`, prefs key `slaEvidences`.
- 11 judul point tetap; user hanya edit lokasi + foto + toggle "Tidak ada kegiatan".
- Halaman: `SlaEvidenceListPage` → `SlaEvidenceFormPage` → `SlaPdfPage`.
- Unggah: file picker (`withData: true` + fallback `file.path`), tempel (`Pasteboard.image`, `Ctrl/Cmd+V`), tarik-jatuh (`DropTarget`). Helper tunggal `_addPhotoBytes()`, maks 12 foto/point.
- PDF: mengikuti contoh 10 halaman — tanpa halaman judul (judul di baris pertama halaman 1); semua teks Carlito-Bold 18 pt center, jarak 31,7 pt, `LOKASI` tanpa titik dua; point berfoto halaman baru, point tanpa foto (termasuk noActivity) berurutan digabung maks 4/halaman; `TIDAK ADA KEGIATAN` = teks biru `#5B9BD5` sekali per halaman di tengah. Nama `EVIDENCE SLA BULAN {BULAN} {TAHUN}.pdf`.
- Grid SLA (`buildSlaPhotoGridWidget()`): 2 kolom × 3 baris, sel 259×194 pt, gap 5 pt, margin 36 pt, `BoxFit.contain`; maks 6 foto/halaman, sisanya halaman lanjut dengan header diulang; foto ganjil lebar penuh baris, center, tinggi proporsional.
- Daftar SLA: kartu judul `EVIDENCE SLA {LOKASI} {BULAN} {TAHUN}`, deskripsi `{updatedAt} - Draft/Selesai`. Form SLA: `PopScope` + dialog 3 aksi (Ya/Tidak/Simpan draft pekerjaan) saat keluar dengan perubahan.
- Kartu daftar (SLA/Inspeksi/PIC/Staff) memakai `Card` (bukan Container+BoxDecoration) agar ListTile punya Material ancestor. Dialog master memakai widget Stateful (_LocationDialog, _UnitPickerDialog, _UnitDialog, _PicDialog, _StaffDialog) yang memiliki & dispose TextEditingController sendiri.
- Preview PDF (SLA & Inspeksi): `_ZoomablePdfPreview` — raster langsung per halaman (`Printing.raster`, **indeks 0-based**, dpi 120, token pembatal), jumlah halaman di-dedup per objek, ukuran kertas dari raster + label A4, zoom atas (persentase+slider+−/+) dari tengah kertas, wheel/pinch dari kursor, navigasi bawah `|‹ ‹ n/total › ›|` + swipe, Cetak/Bagikan di header.
- Warna kartu daftar (Inspeksi/SLA/PIC/Staff) via `_cardPalette(context)` dari `MacThemeScope.mode` — Terang putih, Gelap #29292B, Sistem dari `MediaQuery.platformBrightness` (tidak memakai `Theme.of(context)` agar tidak terbalik).
- Sidebar: logo `logo_tamesti.png`, menu Beranda/Inspeksi/Evidence SLA/Pengaturan Master/Verifikasi Dokumen; kontrol Tampilan di bawah, footer satu baris `v0.5.3-alpha+1 · © DynaiSpace` sejajar kiri dengan toggle. Print = simpan PDF sementara + buka di viewer OS (tanpa plugin `printing`, stabil untuk printer jaringan). Form SLA: Simpan punya pilihan Draft/Selesai yang men-set `isFinalized`. Kertas preview bergaya `PdfPreviewPage` (raster langsung tetap dipakai). Ikon Windows/Android digenerate dari `dynaispace-logo-mark.png`. Build Windows: penerbit MSIX `CN=dhyminho` + self-signed; Android release APK dengan keystore `upload-keystore.jks` (key.properties, gitignore). Pengecekan otomatis GitHub Releases `dhylo/dynaispace-release` saat startup (dialog Unduh/Nanti, aset .msix/.apk). Seed Master: tombol "Isi Data Master" menambah 61 unit, 8 lokasi dasar, dan 8 lokasi gabungan `UP3 ... & ULP TERSEBAR` (manual, SharedPreferences). Toolbar zoom bawaan `PdfPreview` dinonaktifkan. Simpan PDF SLA pakai dialog folder (`saveFile(bytes:)`), SnackBar 3 detik + tombol Buka (`openFileWithOs`).
- Grid SLA: gap 5 pt (header→foto 10 pt); 4 foto atas fixed 259×194 (4:3); baris akhir tinggi natural rasio, portrait lebih tinggi; tepat 2 foto = 1 kolom×2 baris lebar penuh. Rotasi foto disimpan JPEG quality 95. Watermark canvas: layer di atas background abu, FittedBox cover + ClipRect. Kontrol auto-hide pakai Visibility. Byte bukan gambar divalidasi & dilewati saat render (tidak menghapus data); tombol Pulihkan Foto memindai file orphan.
- Preview: kontrol floating auto-hide + hover, watermark logo/brand DynaiSpace di belakang kertas.
- Foto Inspeksi & SLA: tombol putar kiri/kanan 90° (PNG lossless, hash lama dibersihkan) + tahan-geser untuk urutan; Inspeksi hitung ulang composite, SLA pakai ReorderableListView horizontal.
- Daftar SLA: kartu + pill `lokasi • bulan • n point`, search + filter periode. Tombol tambah langsung buat evidence dengan lokasi kosong. Form SLA: Ctrl+V/Cmd+V paste ke point aktif (kartu ditandai; tanpa point aktif → pesan, bukan point 1); lokasi umum = dropdown Master Lokasi + opsi `Lainnya...` dan pintasan Kelola Master Lokasi; lokasi wajib diisi (validasi di simpan & generate PDF); tanpa lokasi per point (model `SlaPoint` tanpa field `lokasi`); loading upload via `runBusy`, kuota foto + konfirmasi hapus foto.
- Grid inspeksi portrait: 2 foto = 1 baris × 2; 3 foto = 1 baris × 3; 4 foto = 2 + 2; 5 foto = 3 + 2; ≥6 = 3 per baris. Gap 1 cm, contain, tinggi kotak mengikuti konten (tanpa blank bawah).
- Simpan PDF inspeksi: `saveFile(bytes: _currentBytes)` — plugin menulis ke folder pilihan user; tanpa `Uri.parse`/auto-increment. Ekstensi `.pdf` dipaksa setelah dialog (rename dengan nama unik). Tombol Buka → `Process.start` (explorer/open/xdg-open). SLA masih simpan ke folder internal app.
- Loading: `AppStore.busy` = `ValueNotifier<int>` + `_BusyOverlay` via `ValueListenableBuilder` di `MaterialApp.builder` (tanpa `notifyListeners()`); `saveAll()` terbungkus runBusy; spinner inline di tombol Simpan PDF/Draft/Laporan/Simpan SLA. SnackBar simpan 3 detik. Pill lokasi+tanggal kompak menggantikan subtitle daftar Inspeksi.
- Performa: cache byte `ImageStorage` (32 entri), tanpa `loadImageFilename()` redundan; font Google SLA di-cache statis; foto tetap kualitas asli di PDF.
- Aturan foto: `pw.MemoryImage(byteAsli)` langsung di widget tree PDF — tanpa re-encode (`combineImagesToGrid`/`encodeJpg`). `pdf` menanam JPEG byte-for-byte; menghindari gagal decode foto clipboard.

## Core data model
- `Inspection`: `sigX`, `sigY` (0–1), `sigW` (0.5–1.15), `sigLayoutVersion`, `sigAbsolute`, `sigPosV2`
- `sigLayoutVersion = 9`: area drag terlihat jelas, default layout lama di-reset
- UI `v0.2.0-alpha`: shell macOS, tema light/dark, font Inter bundled

## Signature layout (PDF)
- Slot size: `_pdfSigSlotW = 225.0`, `_pdfSigSlotH = 102.0` (pt)
- TTD base at `_sigNameTop = 90.0` pt di bawah slot top
- Overlap max: `_sigOverlapPt = 18.0` pt (base 90 → 108 pt)
- Move up: `_sigUpPt = 33.0` pt (sentuh baris "Mengetahui,")
- Signature page height: `_sigFooterH = 140.0` pt

## PDF page size
- `_pdfPageW = 595.28`, `_pdfPageH = 841.89` (A4 dalam pt)

## Raster config
- `_signatureRasterDpi = 110.0`

## Editor layout
- `_sigMinScale = 0.5`, `_sigDefaultScale = 0.75`, `_sigMaxScale = 1.15`
- TTD drag delta tidak dibagi zoom — koordinat poin child `InteractiveViewer`
- Child `InteractiveViewer`: `SizedBox(_pdfPageW, _pdfPageH)`
- Overlay posisi: koordinat poin (tanpa `* scale`)
- Raster `BoxFit.fill` untuk 1:1 mapping

## State variables (_PdfPageState)
- `_sigBytes`: `Uint8List?` (base64-decoded PNG signature)
- `_sigAspect`: `double` (width/height PNG)
- `_sigX`, `_sigY`: 0–1 (posisi relatif slot)
- `_sigW`: scale 0.5–1.15

## Key functions
- `_buildPageSigEditor()`: editor preview PDF + overlay TTD
- `_buildPageSignature()`: render TTD di PDF (baris 1857)
- `_defaultSignatureY(sig, scale)`: hitung posisi default Y dari scale
- `_signatureImageSizeFromAspect(aspect, scale)`: `[w, h]` pt dari PNG aspect dan scale
- `_loadSavedSigPosition()`: tuple `(sigW, sigX, sigY)` dari data tersimpan atau default

## Transform API
- `translateByDouble(tx, ty, 0, 1)` instead deprecated `translate(tx, ty)`
- `scaleByDouble(sx, sy, sz, 1)` instead deprecated `scale(sx, sy, sz)`

## Toolbar (editor mode)
- Ganti File (upload), Reset, Batal (cancel), Simpan (save)
- Slider ukuran TTD di area toolbar (vertical layout)

## Toolbar (preview mode)
- Upload TTD/Stempel di kanan
- `canChangeOrientation: false`, `canDebug: false`, `allowPrinting: true`, `allowSharing: true`

## Commit convention
- Format: `<type>(sig): <deskripsi> (<tag>)`
- Tag: `vX.X.X-alpha`
- Batal otomatis revert karena `_enterEditMode()` selalu baca ulang posisi dari `widget.data`

## Guard pattern
- `sigMoveH.clamp(1.0, double.infinity)` dipakai di drag handler untuk mencegah pembagi nol (defensif, bukan bug).
