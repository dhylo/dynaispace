# Changelog

## v0.6.7-alpha
- Perbaikan diagnosis update/uninstall: status dan error ditampilkan di dalam dialog, serta jejak proses ditulis ke `%TEMP%\dynaispace-update.log`.
- Tombol `Pasang ulang` dan `Copot` kini selalu tersedia lewat menu **Cek Update** manual, tidak hanya saat ada versi lebih baru.
- Versi aplikasi `0.6.7-alpha+4` (MSIX `0.6.7.1`, Android `versionCode 4`).

## v0.6.6-alpha
- Bahasa: seluruh teks UI yang masih Inggris kini memakai Bahasa Indonesia (`Baru`, `Instal`, `Ruang Kerja`, `Cetak PDF`, dll.); mode Inggris tetap tersedia.
- Update: indikator progres unduh, tombol dinonaktifkan saat proses, dan versi dikembalikan bila instal gagal.
- Uninstall: aplikasi tetap dihapus bila sertifikat gagal dihapus, dengan status yang jelas.
- Versi aplikasi `0.6.6-alpha+3` (MSIX `0.6.6.1`, Android `versionCode 3`).

## v0.6.5-alpha

- Uninstaller native Dart (`dynaispace-uninstall.exe`): hapus MSIX package + cert + sisa file.
- Update in-app (Windows + Android): stream download dan auto-install tanpa buka browser.
- Menu uninstall di dialog update (Windows saja).
- Versi aplikasi `0.6.5-alpha+2` (MSIX `0.6.5.1`, Android `versionCode 2`).

## v0.6.4-alpha

- Urutan Evidence SLA: draft di puncak per bulan, lalu bulan terbaru, tie-break `updatedAt` terbaru.
- Sidebar: animasi hover lebih halus dan logo saat collapsed memakai ikon aplikasi.
- Ikon aplikasi Windows `app_icon.ico` diregenerasi menjadi multi-size (16px sampai 256px).
- Versi aplikasi `0.6.4-alpha+1` (MSIX `0.6.4.0`).

## v0.6.3-alpha

- Logika edit SLA disamakan dengan Inspeksi: form mengedit clone, `updatedAt` diperbarui saat simpan Draft/Selesai lewat `saveSlaEvidence`.
- Waktu simpan ditampilkan dengan label WITA di kartu Inspeksi, SLA, dan Recent work Beranda; tanggal SLA memakai nama bulan lengkap.
- Form Inspeksi (tambah/edit), halaman Dokumentasi, dan preview PDF (Inspeksi & SLA) kini fullscreen tanpa sidebar.
- Sidebar: grup `TAPAS HUB` untuk Inspeksi & SLA, grup `EDITING` dengan menu coming soon `CapCut PRO`.
- Ikon aplikasi Windows (MSIX) memakai `dynaispace-logo-mark.png`; logo QR/barcode & watermark tetap Tamesti.
- Versi aplikasi `0.6.3-alpha+1` (MSIX `0.6.3.0`).

## v0.6.1-alpha

- Logo di tengah QR/barcode PDF dan watermark preview dikembalikan ke `logo_tamesti.png`; teks watermark dihapus. Logo Beranda tetap DynaiSpace.
- Sidebar: grup menu `Work` diganti menjadi `TAPAS HUB`, berisi Inspeksi Bulanan dan Evidence SLA Bulanan.
- Sertifikat TTD tidak berubah: tetap `PT. TAMESTI PALIKSSA SEJAHTERA` dengan fingerprint yang sama.
- Versi aplikasi `0.6.1-alpha+1` (MSIX `0.6.1.0`).

## v0.6.0-alpha

- **Ekspor/Impor Pekerjaan**: kartu Inspeksi & Evidence SLA kini punya tombol Ekspor (JSON portabel, gambar disematkan base64). Tombol Impor di header membuat salinan dengan ID baru dan menyimpan ulang gambar dengan hash baru — data lama tidak ditimpa.
- **Status kartu SLA**: badge `DRAFT`/`SELESAI` dipindah ke trailing dan memakai warna yang sama dengan Inspeksi (oranye/hijau). Subtitle kartu tidak lagi dipotong pada jendela desktop yang luas; ellipsis tetap ada untuk jendela sempit.
- **Modal pembaruan**: sekarang membaca versi terakhir user (SharedPreferences dibandingkan dengan versi aplikasi), lalu menampilkan semua log rilis sejak versi tersebut. Modal "Apa yang baru" muncul sekali setelah update.
- Model data dipindahkan ke `lib/models/` dan penyimpanan gambar ke `lib/storage/` tanpa mengubah format data — data versi lama tetap terbaca.
- Versi aplikasi `0.6.0-alpha+1` (MSIX `0.6.0.0`); rilis GitHub `v0.6.0-alpha` dengan aset `dynaispace-0.6.0.msix`, `dynaispace-0.6.0.apk`, dan `dynaispace.cer`.

## v0.5.3-alpha

- Rebrand lanjutan: package/binary/folder/branch jadi `dynaispace`, identitas Android/iOS `com.dhyminho.dynaispace`, logo dan ikon transparan.
- Logo mark ditingkatkan (kontras/saturasi), horizontal logo diperketat (padding internal dikurangi), ikon launcher diregenerasi.
- Pengaturan **Bahasa Indonesia / English** untuk seluruh antarmuka; teks PDF tetap Bahasa Indonesia agar format dokumen resmi tidak berubah. Pilihan bahasa tersimpan di SharedPreferences.
- Perbaikan overflow sidebar pada jendela pendek: area menu kini scrollable, footer tetap, dan mode collapsed memakai kontrol ringkas.
- Path data Windows dikembalikan ke `com.example\lapbulterbul` (`ProductName`), sehingga data lama tetap terbaca setelah rebrand.
- Rebranding ke **DynaiSpace** — “Everything works better together.” Logo horizontal/mark, warna brand (blue primary + violet accent), Inter, dan ikon aplikasi Windows/Android baru.
- Beranda bergaya workspace: sidebar persisten yang bisa collapse, tombol `+ New`, welcome state “Your space. Your momentum.”, recent work dari data nyata, dan menu masa depan berlabel *coming soon* (Projects, Tasks, Documents, Dynai AI).
- Tema Light/Dark/System diselaraskan dengan token DynaiSpace; rich motion (fade/slide stagger + ambient glow) dengan opsi **Motion minimal** yang menghormati preferensi reduced-motion.
- Identitas MSIX: `display_name: DynaiSpace`, `publisher: CN=dhyminho`, `identity_name: com.dhyminho.dynaispace`. Endpoint updater dan `applicationId` Android tetap.
- Versi aplikasi `0.5.3-alpha+1` (MSIX `0.5.3.0`); rilis GitHub `v0.5.3-alpha+1` dengan aset `dynaispace-0.5.3.msix`, `dynaispace-0.5.3.apk`, dan `dynaispace.cer`.

## v0.5.2-alpha

- Aturan final grid SLA: gap kiri/kanan & atas/bawah 5 pt, kecuali header→foto 10 pt; baris terakhir memakai tinggi natural rasio (4:3 → 194 pt, portrait lebih tinggi) dibatasi sisa halaman.
- Foto hasil rotasi disimpan sebagai JPEG quality 95 agar thumbnail tidak rusak setelah update.

- Gap semua baris foto SLA kembali konsisten 5 pt (spacer center dihapus).
- Watermark akhirnya tampil: background abu jadi layer paling bawah, watermark di atasnya. Kontrol auto-hide pakai `Visibility` agar tidak mengacaukan accessibility tree.

- Foto baris bawah SLA memakai sisa ruang halaman lebih penuh (contain, tanpa crop). Watermark tetap di tengah tapi dibesar & opasitas diturunkan agar terlihat di kiri/kanan kertas.
- Thumbnail Inspeksi/SLA kini memakai `safeImageMemory` (validasi + `errorBuilder`) agar `Invalid image data` tidak mengganggu form.
- Semua notifikasi SnackBar durasinya **4 detik** dan punya tombol Tutup/Buka (flutter 3.47.4 default `persist = action != null`, jadi `persist: false` ditambahkan eksplisit).

- Evidence SLA: run `noActivity` berurutan → 1 halaman dengan header diskalakan agar muat; poin kosong tanpa centang → 1 halaman sendiri tanpa label.
- Evidence SLA: tombol "+" ganti jadi "Tambah" (seperti Inspeksi); tambah tombol PDF di kartu sebelah tombol edit.
- Sidebar: area scroll menu diperbaiki — ganti `Flexible(fit: FlexFit.loose)` dengan `Expanded` dan hapus `const Spacer()` agar footer langsung muncul setelah menu, tanpa celah kosong.
- Close confirmation modal: klik tombol X/Alt+F4 menampilkan dialog konfirmasi sebelum aplikasi ditutup.

- Watermark dibungkus `ClipRect` agar tidak lagi muncul di navbar (hanya di area canvas abu).
- Grid SLA: tepat 2 foto kini **1 kolom × 2 baris** lebar penuh 523 pt, `contain`, center vertikal; foto 5–6 di baris akhir di-center di sisa ruang halaman.
- Perbaikan error preview: watermark kini memakai `SizedBox.expand` + `FittedBox(BoxFit.cover)` supaya tidak overflow pada canvas kecil.
- Grid SLA dikoreksi: 4 foto pertama tetap 259×194 (4:3, gap 5 pt); hanya baris terakhir yang menyesuaikan sisa ruang bawah dengan foto di-center di sel (contain, tanpa crop).
- Dialog Pulihkan Foto hanya menampilkan file yang lolos validasi gambar.
- Perbaikan foto rusak (revisi): byte tidak valid hanya dilewati saat render PDF — **tidak lagi menghapus hash/foto/data user otomatis**. Validasi diperlonggar: magic bytes **atau** `img.decodeImage` berhasil, sehingga format seperti BMP tidak salah terklasifikasi. `ImageStorage.saveImage` tetap menolak byte bukan gambar.
- Tombol **Pulihkan Foto** di form SLA: pindai file gambar orphan di folder `images`, pilih foto + point tujuan, lalu tambahkan kembali ke `p.fotos`.
- Grid SLA memakai aturan lebar-penuh: area 523pt, gap 5pt; lebar tiap foto proporsional rasio sehingga satu baris penuh, tinggi mengikuti rasio. Jika total tinggi tidak muat, tinggi diskalakan turun dengan `contain` (tanpa crop/gepeng); foto portrait di baris akhir tetap di-center di selnya.
- Preview: band kontrol dihapus, zoom/pagination floating + auto-hide + muncul saat hover. Watermark logo & brand di belakang kertas (desktop: PT. TAMESTI PALIKSSA SEJAHTERA, mobile: PT. TAPAS).
- Grid foto SLA adaptif: tinggi tiap baris mengikuti foto paling portrait (tanpa crop, tetap contain); untuk tepat 2 foto baris di-center vertikal.
- Preview PDF: kontrol zoom & pagination pindah ke area abu-abu di luar kertas (kertas menyusut), auto-hide setelah 3 detik dan muncul saat disentuh/zoom.

## v0.5.1-alpha

- Perbaikan notifikasi update: pengecekan dipindah dari `App.build` ke `HomePage` agar `showDialog` punya `Navigator`. Tombol **Cek Update** ditambahkan di sidebar; kegagalan request tetap diam di UI tetapi dicatat di log.

## v0.5.0-alpha

- Bump versi aplikasi ke `0.5.0-alpha+1` (MSIX `0.5.0.0`) dan rilis GitHub `v0.5.0` dengan aset MSIX + sertifikat + APK. Update checker akan menampilkan dialog unduh bagi pengguna versi lama.

## v0.4.0-alpha

- Foto di form **Inspeksi** dan **SLA**: tombol putar kiri/kanan 90° (PNG lossless, hash lama dibersihkan) dan tahan-geser untuk mengurutkan ulang foto. Urutan baru otomatis memengaruhi `composite`/PDF.
- Penandatanganan: MSIX self-signed (`CN=TAPAS`) lewat `msix`; Android release APK ditandatangani keystore baru (`upload-keystore.jks`, kredensial di `android/key.properties` yang di-gitignore). Update checker kini aktif di Windows (.msix) dan Android (.apk).
- Build Windows: konfigurasi MSIX (`CN=TAPAS`, identitas `com.tapas.laporankegiatan`) via `dart run msix:create`. Auto-check update saat startup dari GitHub Releases `dhylo/tapas-release`, dialog Unduh/Nanti untuk file `.msix`; offline diabaikan.
- Seed Master Lokasi/Unit: tombol **Isi Data Master** kini juga menambah 8 lokasi gabungan `UP3 ... & ULP TERSEBAR` (selain 8 lokasi dasar & 61 unit) untuk dropdown Lokasi Umum SLA. Tetap manual, tanpa auto-seed, penyimpanan SharedPreferences.
- Tombol Print sekarang menyimpan PDF sementara lalu membukanya di aplikasi default OS — printer jaringan kantor ditangani viewer Windows, bukan plugin `printing` yang menggantung di `CreateDC`/`StartDoc`.
- Form SLA: tombol Simpan menawarkan pilihan **Draft** atau **Selesai**; status `isFinalized` kini benar-benar tersimpan dan tampil di daftar. "Simpan draft pekerjaan" saat keluar tetap memaksa Draft.
- Footer versi/copyright sidebar disejajarkan dengan pinggir kiri kontrol Tampilan.
- Preview: kertas kini mengikuti gaya `PdfPreviewPage` bawaan `printing` (putih, shadow tipis, margin simetris, `AspectRatio` + `BoxFit.cover`) agar tampil seperti halaman A4 standar; raster langsung tetap dipakai.
- Sidebar footer jadi satu baris: `v0.4.0-alpha+1 · © TAPAS` (deskripsi "Inspeksi & Monitoring" dihapus).
- Sidebar: logo aplikasi memakai `assets/images/logo_tamesti.png`, menu **Evidence SLA Bulanan** ditambahkan setelah Inspeksi Bulanan, kontrol Tampilan dipindah ke bawah, dan versi `v0.4.0-alpha+1` ditampilkan di footer (belum ada pengecek update otomatis).
- Ikon Windows (`app_icon.ico`) dan Android (`mipmap-*/ic_launcher.png`) digenerate ulang dari `logo_tamesti.png`.
- Preview: label "A4" dihapus; rasio kertas tetap dari hasil raster.
- Perbaikan urutan halaman preview (SLA & Inspeksi): `Printing.raster` memakai indeks 0-based, jadi halaman 1 tidak lagi hilang/terlewat. Jumlah halaman dihitung dengan dedup nomor objek PDF agar PDF bertanda tangan tidak kehitung lebih banyak. DPI preview naik ke 120; ukuran kertas diambil dari hasil raster.
- Mode Tampilan **Sistem**: warna kartu kini mengikuti `MediaQuery.platformBrightness` (bukan `Theme.of(context).brightness`), sehingga tidak terbalik lagi.
- Preview PDF tidak lagi memakai `PdfPreview`: halaman di-raster langsung lewat `Printing.raster(pages:[n], dpi:90)` → PNG. Urutan halaman pasti, tidak ada loading macet, dan pindah halaman membatalkan raster lama lewat token.
- Zoom wheel/Ctrl+scroll & pinch sekarangmembersihkan focal point (kursor/jari); tombol `+/−` dan slider zoom dari tengah kertas.
- Warna kartu (Inspeksi, SLA, PIC, Staff) kini diambil eksplisit dari mode Tampilan Terang/Gelap, tidak lagi terbalik saat ganti tema.
- Preview PDF mengikuti model viewer modern: kontrol zoom atas (`persentase + slider + −/+`) dan navigasi bawah tengah (`|‹ ‹ n/total › ›|`), swipe tetap aktif. Tombol **Print/Bagikan** dipindah ke header. Overlay dan judul kartu kini memakai warna `colorScheme` eksplisit agar terbaca di mode gelap.
- Perbaikan preview gepeng & loading: `BoxFit.contain`, `PdfPreview` tidak di-remount tiap pindah halaman (raster ulang dipicu callback `build` baru), dan `Theme(light)` pada preview dihapus.
- Preview PDF sekarang **1 halaman per layar** (lebih ringan): hanya halaman aktif yang di-raster lewat `pages: [n]`, navigasi dengan **geser kiri/kanan** atau tombol `‹ / ›` + indikator `n / total`.
- Perbaikan bug zoom: `InteractiveViewer` bawaanFlutter selalu menjadikan wheel mouse sebagai zoom — kini `scaleFactor` dinonaktifkan sehingga scroll tanpa Ctrl tidak zoom; Ctrl+scroll, pinch, dan tombol zoom tetap berfungsi.
- Perbaikan error saat edit Master Lokasi: kartu daftar (SLA, Inspeksi, PIC, Staff) kini `Card` bukan `Container` + `BoxDecoration`, sehingga `ListTile` punya ancestor `Material` untuk splash/background. Controller dialog Master Lokasi dan pemilih Unit kini dimiliki widget dialog itu sendiri (dispose di `dispose()`), menghilangkan `TextEditingController was used after being disposed` dan `_dependents.isEmpty`.
- Form SLA: **Lokasi Umum** kini dropdown dari Master Lokasi (plus opsi `Lainnya...` untuk ketik manual), dengan tombol pintasan **Kelola Master Lokasi**. Lokasi lama di luar master tetap terbaca sebagai `Lainnya...`.
- Preview PDF: perbaikan bug scroll yang tanpa sengaja zoom — status Ctrl kini dilacak eksplisit lewat key event (bukan `HardwareKeyboard`), dan direset saat fokus hilang. Tampilan halaman jadi kertas putih berbayangan di atas latar abu-abu.
- Preview PDF (SLA & Inspeksi): zoom dengan **Ctrl+scroll** di desktop dan **cubit** di Android lewat `InteractiveViewer` + `TransformationController` milik sendiri; tombol perkecil/perbesar/reset, Print, dan Bagikan tersedia di overlay. Rasterisasi dikunci 90 dpi, widget dibungkus `RepaintBoundary`, dan byte PDF tidak di-generate ulang saat rebuild.
- Form SLA: Ctrl+V/Cmd+V sekarang menempel ke point yang sedang dipilih (kartu aktif ditandai); jika belum ada point dipilih muncul pesan `Pilih point dulu sebelum paste` — tidak lagi jatuh ke point 1 atau kalah fokus dari field lokasi.
- Form SLA: keluar dengan perubahan belum disimpan kini memunculkan konfirmasi 3 aksi — **Ya** (buang & keluar), **Tidak** (tetap di form), **Simpan draft pekerjaan** (simpan lalu keluar).
- Daftar SLA: judul kartu jadi `EVIDENCE SLA {LOKASI} {BULAN} {TAHUN}`; deskripsi jadi `{tanggal updatedAt} - Draft/Selesai`.
- PDF SLA: point `noActivity` yang berurutan digabung jadi satu halaman (maks 4 point) dengan satu label `TIDAK ADA KEGIATAN` berwarna biru `#5B9BD5` — menghemat kertas saat print.
- Grid foto SLA: foto ganjil di baris terakhir memakai sel kosong — di-center dan diperbesar proporsional lebar penuh baris, dibatasi sisa ruang halaman (tanpa crop).
- Layout PDF SLA disamakan dengan `OUTPUT CONTOH EVIDENCE SLA.pdf`: tanpa halaman judul terpisah (judul jadi baris pertama halaman 1), semua teks Calibri-Bold 18 pt (via `carlitoBold`) center dengan jarak 31,7 pt, baris `LOKASI` tanpa titik dua, grid 2 kolom × 3 baris sel 259×194 pt gap 5 pt margin 36 pt, foto `contain` tanpa crop, maks 6 foto per halaman (sisa lanjut halaman baru dengan header diulang), point tanpa foto hanya menampilkan header, dan `TIDAK ADA KEGIATAN` berupa teks gelap `#252525` di tengah halaman (kotak merah dihapus). Point tanpa foto berurutan kini boleh berbagi halaman (contoh: POINT 2 + POINT 3).
- Performa: overlay loading kini memakai `ValueNotifier<int> busy` + `ValueListenableBuilder`, tidak lagi memicu `notifyListeners()`/rebuild seluruh `MaterialApp` saat save/upload.
- Performa: `ImageStorage.loadImage()` menyimpan cache byte (maks 32 entri); `buildPdf()` dan render PDF SLA tidak lagi memeriksa eksistensi file dua kali per foto.
- Performa: font `PdfGoogleFonts.interRegular()/interBold()` SLA di-cache statis agar tidak fetch ulang. Kualitas foto di PDF tetap original (tanpa kompresi).
- UI: notifikasi **Simpan PDF** (Inspeksi & SLA) auto-close dalam 4 detik.
- UI: daftar Inspeksi — subtitle diganti pill kompak `lokasi • tanggal • n temuan` (rounded 99, teks 10 pt tebal, warna primary, ellipsis). Badge dua baris yang sebelumnya ditambahkan dihapus.
- UI: feedback loading — overlay global "Memproses..." untuk proses async (via `AppStore.runBusy`, juga dipakai `saveAll()`), spinner inline pada tombol Simpan PDF, Simpan Draft/Laporan, dan Simpan form SLA. Tombol **Buka** memakai overlay singkat saat meluncurkan aplikasi default (helper `openFileWithOs` dipakai bareng Inspeksi & SLA).
- Evidence SLA: daftar laporan kini kartu dengan pill kompak `lokasi • bulan • n point`, dilengkapi pencarian lokasi/bulan dan filter periode.
- Evidence SLA: **Simpan PDF** sekarang memakai dialog pilih folder (`saveFile(bytes:)`) seperti Inspeksi; ekstensi `.pdf` dipaksa, notifikasi 4 detik, dan tombol **Buka** tersedia. Auto-increment folder internal dihapus.
- Evidence SLA: tombol tambah langsung membuat laporan dengan lokasi kosong; kolom **Lokasi** di form wajib diisi sebelum simpan maupun generate PDF.
- Form SLA: field lokasi per point dihapus (sudah ada lokasi umum); field `lokasi` juga dihapus dari model `SlaPoint` & JSON; PDF memakai `widget.data.lokasi` pada baris `LOKASI:`.
- Form SLA: upload foto (picker, paste, drag & drop) menampilkan overlay loading; kuota foto ditampilkan (`n/12 · sisa m`) dan hapus foto minta konfirmasi.
- Fitur baru: **Evidence SLA Bulanan** — laporan 11 point tetap, satu point per halaman PDF + halaman judul.
- Data model terpisah: `SlaEvidence` → `SlaPoint` (11 judul tetap), disimpan di `AppStore.slaEvidences` (prefs key `slaEvidences`).
- Form Evidence SLA: edit lokasi, bulan, toggle "Tidak ada kegiatan", dan foto per point (maks. 12 foto/point).
- Upload foto 3 mode: **file picker** (`withData: true` + fallback baca dari `path` saat `bytes == null` di desktop), **paste** (`Ctrl/Cmd+V` via `Pasteboard.image`), dan **drag & drop** (`DropTarget` per point dengan highlight).
- Preview PDF SLA: toolbar macOS hanya tombol **Simpan PDF**; **Print** memakai tombol bawaan `PdfPreview`.
- Semua halaman PDF dan preview dipaksa A4 (`pageFormat`/`initialPageFormat: PdfPageFormat.a4`).
- Grid foto SLA mengikuti layout Word: 1–6 foto = 2 baris × 3 kolom tinggi 6,85 cm; 7–12 foto = 3 baris × 4 kolom tinggi 4,50 cm; foto pertama rapat margin kiri, terakhir rapat margin kanan; sisa satu foto melebar 2/3 dari baris atas.
- Nama file PDF: `EVIDENCE SLA BULAN {BULAN} {TAHUN}.pdf` dengan auto-increment jika sudah ada.
- Foto ditanam ke PDF **langsung dari byte asli** (`pw.MemoryImage(byteAsli)`), tanpa decode/encode ulang via `image`. `pdf` menanam JPEG byte-for-byte — perbaikan bug foto clipboard tertentu yang thumbnail-nya muncul tapi PDF-nya kosong, sekaligus menjamin tidak ada kompresi.
- Inspeksi & SLA: grid dibangun di widget tree PDF, bukan lagi dari `combineImagesToGrid()`; fallback `compositeImage` hanya untuk data lama yang `images`-nya kosong. Pesan "Tidak ada gambar dokumentasi." muncul jika memang tidak ada byte gambar.
- Inspeksi: grid portrait — 2 foto = 1 baris × 2, 3 foto = 1 baris × 3, 4 foto = 2 + 2, 5 foto = 3 + 2, ≥6 foto = 3 per baris. Campuran 2 portrait + 1 landscape → 2 atas + 1 bawah. Landscape ≤3 foto berdampingan dalam satu baris. Gap 1 cm, foto di-center dan tetap `BoxFit.contain` (tanpa crop/rengang). Semua baris diskalakan proporsional turun bila total tinggi melebihi area; tinggi kotak mengikuti konten sehingga tidak ada blank putih di bawah foto. SLA tetap memakai layout Word 2×3 / 3×4.
- Inspeksi: migrasi `legacyComposite` (`data:image/...`) tidak lagi menggagalkan pembuatan grid; file picker ada fallback baca dari `path` saat `bytes == null`.
- Perbaikan **Simpan PDF** inspeksi: `saveFile(bytes: _currentBytes)` ditulis langsung oleh `file_picker` ke folder pilihan user (desktop) / storage aplikasi (mobile). `Uri.parse` yang merusak path Windows dan `writeAsBytes` manual dihapus; auto-increment nama file tidak dipakai lagi (desktop meminta konfirmasi overwrite). Ekstensi `.pdf` dipaksa setelah dialog: kalau user mengetik nama tanpa `.pdf` (Windows tidak menambahkannya otomatis), file direname ke `.pdf` dengan nama unik bila sudah ada. Tombol **Buka** sekarang membuka file dengan aplikasi default OS (`explorer.exe` / `open` / `xdg-open`) — sebelumnya memanggil `File.open()` yang hanya membuka handle baca/tulis sehingga tidak ada aksi terlihat.
- Perbaikan build Android: `compileSdk = 36`, `file_picker ^10.3.0`, AGP 9.0 deprecated API cleanup.

## v0.3.0-alpha+1

- PDF: render grid tunggal (bukan per-foto), muat semua foto 1 halaman A4.
- Grid regenerate otomatis saat foto dihapus dari form.
- Perbaiki warning unused variable di `_updateCompositeForSave()`.

## v0.3.0-alpha

- Fitur foto: simpan file byte-for-byte ke app storage (hash-based), migrasi base64 otomatis.
- PDF Render: grid adaptif (mengikuti foto terbesar) tanpa pemotongan (crop), muat 1 halaman A4.
- Preview: tombol "Simpan PDF" dengan nama file format `INSPEKSI BUJP $UNIT $BULAN TAHUN`.
- Preview: penomoran otomatis nama file jika sudah ada (` 2`, ` 3`, dst).
- UI: penyesuaian warna `surfaceContainerHighest` dark theme agar lebih kontras (#232325).

## v0.2.2-alpha

- Perbaikan build error (missing parenthesis) di halaman Preview PDF.
- Perbaikan layout preview: Sidebar dan Toolbar kembali mengikuti tema aplikasi (Dark/Light), hanya area kanvas PDF dan editor TTD yang dipaksa tetap terang.

## v0.2.1-alpha

- Tambah toggle tema (Terang, Gelap, Sistem) di sidebar dengan penyimpanan permanen.
- Tambah tombol kembali otomatis di toolbar dan shortcut `Esc`.
- Sederhanakan garis bantu editor TTD (satu kotak dashed + garis nama).
- Paksa tema terang pada area preview PDF dan editor TTD untuk kejelasan.
- Perbaikan layout form temuan untuk mencegah artefak visual (barcode/overflow).

## v0.2.0-alpha

- Restyle UI penuh bergaya macOS: sidebar, toolbar, grouped list, kartu, tombol, dialog, dan form.
- Tambah tema terang/gelap yang mengikuti sistem operasi.
- Bundle font Inter untuk tipografi konsisten lintas platform.
- Tambah token UI reusable di `lib/ui/`.
- Layout dan logika PDF tetap tidak berubah.

## v0.1.2-alpha

- Default ukuran TTD menjadi 75%, dengan slider rentang 50%–115%.
- Garis bantu editor diperluas untuk menampilkan seluruh area drag, termasuk batas naik 33 pt.
- Data posisi/layout lama di-reset ke default aman melalui `sigLayoutVersion = 9`.

## v0.1.1-alpha

- Perbaikan revert posisi saat tombol Batal: editor selalu baca posisi terakhir dari data tersimpan, bukan dari memori sementara.
- `_loadSavedSigPosition()` dibuat sebagai satu sumber kebenaran untuk `sigW`, `sigX`, `sigY` di `initState` dan `_enterEditMode()`.
- `_cacheSignature()` dipindah ke sebelum `setState` untuk menghindari 1 frame overlay kosong.
- Rapikan formatting di baris 2488.
- `sigMoveH.clamp(1.0, double.infinity)` dipertahankan sebagai guard pembagi nol (bukan bug, tapi defensif).

## v0.1.0-alpha

- Perbaikan editor posisi tanda tangan: preview PDF halaman 1 (tanpa TTD) dengan overlay TTD langsung.
- Drag TTD akurat saat zoom/pan menggunakan `InteractiveViewer` dan `TransformationController`.
- TTD boleh menimpa nama (overlap 18 pt) dan naik hingga menyentuh baris "Mengetahui," (up 33 pt).
- Tombol Upload TTD/Stempel ditambahkan di toolbar preview PDF.
- `sigLayoutVersion = 8` untuk kompatibilitas layout baru.
- Mode edit menampilkan slot outline dan garis bantu.
