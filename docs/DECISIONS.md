# DECISIONS

## v0.5.3-alpha

- Rebrand lanjutan: package Flutter `dynaispace`, identitas Android/iOS `com.dhyminho.dynaispace`, binary Windows `dynaispace.exe`, folder kerja `C:\dynaispace`, dan branch `work/dynaispace`. `ProductName` Windows sengaja tetap `lapbulterbul` agar path data lama tidak berubah. Karena `applicationId` Android berubah, data Android lama tidak terbaca (belum ada user test).
- Logo dibuat transparan: mark dari background putih, horizontal dirender ulang dari mark + Inter (varian light navy / dark putih). Ikon Windows dan Android digenerate dari mark transparan tanpa background.
- Lokalisasi memakai peta string ringan di `lib/l10n/app_strings.dart` + `AppLocale.current` (global) dan `AppStore.locale` (prefs `locale`). Semua teks UI melewati `tr()`; teks PDF sengaja tidak melewatinya supaya dokumen tetap Bahasa Indonesia. Nilai data (`Draft`, `Selesai`, nama unit/lokasi) tidak diterjemahkan agar JSON lama tetap kompatibel.
- Sidebar: menu dibungkus `Flexible + SingleChildScrollView`, footer fixed; mode collapsed memakai `IconButton` dan ikon lebih kecil untuk menghilangkan overflow vertikal 39 px dan horizontal 8 px.
- `ProductName` Windows dikembalikan ke `lapbulterbul` agar `path_provider` membaca folder data lama. Data sudah disalin ke folder sementara `DynaiSpace` untuk kondisi aplikasi lama yang masih terpasang.
- Rebranding mengikuti `DynaiSpace-Brand-Handoff`: brand **DynaiSpace** dengan tagline “Everything works better together.” Fitur existing (inspeksi, SLA, foto/hash/rotasi/recovery, PDF, TTD, preview/print, master data, update checker, offline) tidak diubah atau disederhanakan.
- Aset logo baru: `dynaispace-logo-mark.png` untuk sidebar collapsed, app icon, launcher Android, dan watermark preview; `dynaispace-logo-horizontal.png` untuk header/sidebar expanded. Ikon Windows/Android digenerate ulang dari logo mark dengan padding persegi agar tidak gepeng.
- Token warna berpusat di `lib/ui/mac_tokens.dart` (brand navy/blue/cyan/violet + neutral). Primary action memakai blue tanpa gradient; gradient hanya untuk ambient glow beranda. Radius kartu 14 px, kontrol 10 px.
- Beranda memakai welcome state terpusat dan recent work dari `AppStore.inspections` + `AppStore.slaEvidences` (data nyata, tanpa dummy). Menu yang belum punya halaman (Projects, Tasks, Documents, Dynai AI) ditampilkan berlabel *coming soon* dan tidak melakukan navigasi.
- Motion: `AnimationController` + `FadeTransition`/`SlideTransition` dengan stagger, serta ambient glow berbasis `CustomPainter` di dalam `RepaintBoundary`. `reducedMotion` disimpan di SharedPreferences dan dikombinasikan dengan `MediaQuery.disableAnimationsOf`.
- Sesuai persetujuan user, keputusan handoff soal menjaga identity/applicationId/endpoint **di-override untuk MSIX saja**: publisher `CN=dhyminho` dan identity `com.dhyminho.dynaispace`. Android `applicationId` dan endpoint updater tetap agar update Android tidak rusak. Sertifikat baru `dynaispace.cer` ikut rilis.
- Nama aset rilis: `dynaispace-0.5.3.msix`, `dynaispace-0.5.3.apk`, `dynaispace.cer`; tag `v0.5.3-alpha` dan judul `v0.5.3-alpha+1` (GitHub API menolak `+` pada `tag_name`). Repo sumber dan distribusi direname menjadi `dhylo/dynaispace` dan `dhylo/dynaispace-release`.
- Build MSIX memakai sertifikat code-signing buatan sendiri (`build/certs/dynaispace.pfx`, subject `CN=dhyminho`, password tidak disimpan di repo). Perintah: `dart run msix:create --certificate-path build/certs/dynaispace.pfx --certificate-password <rahasia>`. Tanpa argumen tersebut `msix` memakai test certificate bawaan sehingga Publisher di manifest tidak cocok dengan `CN=dhyminho`.

## v0.5.2-alpha

- Grid SLA final: gap horizontal & vertikal 5 pt; header ke foto diberi spacer eksplisit 10 pt. Tinggi baris terakhir = `259 / smallestAspect` (4:3 = 194 pt, portrait lebih tinggi), clamped ke sisa ruang halaman — tidak lagi memakai seluruh sisa ruang untuk foto landscape.
- `rotatePhotoHash()` kini memakai `img.encodeJpg(quality: 95)` menggantikan `encodePng`, karena PNG hasil `image` package membuat thumbnail Flutter rusak setelah rotasi/update.
- Spacer center baris terakhir dihapus — aturan gap 5 pt berlaku untuk semua baris.
- Watermark tertutup karena `Container` abu digambar setelahnya. Sekarang urutan Stack: background abu → watermark → GestureDetector transparan + kertas → loading → kontrol.
- Auto-hide kontrol tidak lagi memakai `AnimatedOpacity+IgnorePointer` (menyebabkan `Failed to update ui::AXTree`), tapi `Visibility(visible, maintainState: true)`.
- Baris terakhir grid SLA tidak lagi dibatasi 194 pt; memakai sisa area halaman (clamp 80–600) sehingga foto portrait lebih besar, tetap contain & center di sel.
- Watermark: ukuran 2200 px, opasitas 0,16, tetap FittedBox cover + ClipRect — bagian kiri/kanan terlihat di margin abu, tidak mencolok.
- `safeImageMemory()` dipakai di semua `Image.memory` thumbnail (Inspeksi & SLA) dengan validasi + `errorBuilder` → placeholder `broken_image`; data tidak dihapus.
- Notifikasi: helper `showAppSnack()` memberi durasi 4 detik + aksi Tutup (atau Buka bila ada) untuk semua SnackBar.

- Watermark dibungkus `ClipRect` setelah `FittedBox(cover)` — `cover` membuat child lebih tinggi dari canvas dan tanpa clip bagiannya tampil di navbar. Sekarang terpotong tepat di area abu.
- Grid SLA: tepat 2 foto = 1 kolom × 2 baris, tiap foto lebar 523 pt dengan tinggi proporsional diskalakan agar muat; `contain` + center. Baris terakhir pada 4/6 foto diberi spacer atas/bawah agar center di sisa ruang.
- Watermark: `Column` dengan logo 1100 px di canvas 629 px menyebabkan `RenderFlex overflowed by 528 px`. Sekarang dibungkus `SizedBox.expand` + `FittedBox(fit: BoxFit.cover)` agar diskalakan mengikuti canvas, tetap terlihat di pinggir kertas.
- Grid SLA final: baris sebelum terakhir **fixed 259×194 pt** (4:3, gap 5 pt); baris terakhir memakai sisa ruang halaman dengan lebar kolom 259 pt dan foto `BoxFit.contain` di-center di sel. Tepat 2 foto tetap 259×194 dan baris di-center vertikal.
- `_orphanImageHashes()` sekarang membaca byte tiap file dan hanya mengembalikan yang lolos `isValidImageBytes()`, mencegah `Invalid image data` di `Image.file()` dialog Pulihkan.
- Validasi gambar (revisi setelah insiden penghapusan data): `isValidImageBytes()` = magic bytes PNG/JPEG/GIF/WebP **atau** `img.decodeImage(bytes) != null`. Dipakai di `saveImage()`, grid SLA, dan `_renderPdf`. Saat render, foto invalid **hanya dilewati**; tidak ada penghapusan hash, file, atau `saveAll()` otomatis — data user tidak berubah hanya karena membuka PDF.
- Helper **Pulihkan Foto** di form SLA: `_orphanImageHashes()` memindai `ApplicationSupport/images/*.png` yang tidak direferensikan inspection/sla, lalu dialog grid + dropdown point untuk menambahkan kembali hash ke `p.fotos`. File yang sudah terhapus permanen tidak bisa pulih lewat helper ini.
- Aturan final grid SLA: **lebar dulu**. Setiap baris 2 foto memakai `H = (523 - 5) / (a1 + a2)` dan lebar `H * a`, sehingga baris selalu penuh 523 pt dengan gap 5 pt; dua foto 4:3 menghasilkan 259×194 pt seperti contoh. Foto ganjil lebar penuh. Jika total tinggi > area, semua tinggi diskalakan turun tetapi gambar tetap `BoxFit.contain` dan di-center di sel — tidak crop, tidak gepeng. Baris terakhir portrait yang tidak muat tetap di-center.
- Preview: kontrol kembali jadi overlay floating (tanpa band), auto-hide 3 detik, `MouseRegion.onEnter` pada kedua kontrol memunculkannya. Watermark logo+brand di tengah belakang kertas, opasitas 0,5; teks desktop vs mobile berbeda.
- Grid SLA: tinggi baris = `cellWidth / aspect terkecil` di baris tersebut, diskalakan agar total tidak melebihi area A4. Foto portrait tidak lagi mengecil; tetap `BoxFit.contain`. Tepat 2 foto: sisa tinggi halaman dibagi atas/bawah agar baris center.
- Preview: kontrol dikeluarkan dari overlay kertas menjadi dua band (atas/bawah) di canvas abu; `Column` dengan `Expanded` untuk kertas. `_showControls()` di-call saat pointer/zoom/pindah halaman dan Timer 3 detik menyembunyikan kontrol; `IgnorePointer` saat tersembunyi.

## v0.5.1-alpha

- Update checker tidak bisa dipanggil dari `App.build` karena `context`-nya berada di atas `MaterialApp`/`Navigator`, sehingga `showDialog` gagal dan error-nya tertelan `catch`. Sekarang dipanggil dari `HomePage.initState` (context sudah di dalam Navigator) dengan penanda sekali per sesi di `update_service.dart`. Tombol manual **Cek Update** di sidebar memakai `force: true`; kegagalan jaringan tetap silent dengan `debugPrint`.

## v0.5.0-alpha

- Rilis berikutnya memakai tag `v0.5.0`; versi lokal (`pubspec`, `lib/version.dart`, `msix_version`) disamakan `0.5.0-alpha+1` / `0.5.0.0` agar update checker mendeteksi pembaharuan.

## v0.4.0-alpha

- Rotasi & urutan foto (Inspeksi + SLA): rotasi memakai `img.copyRotate` + `encodePng` (lossless), disimpan sebagai hash baru; hash lama dihapus hanya jika tidak direferensikan data lain maupun form aktif. `ImageStorage.deleteImage()` juga membersihkan cache. Urutan SLA pakai `ReorderableListView.builder` dengan `onReorderItem` (Flutter 3.47, `onReorder` sudah deprecated); grid Inspeksi pakai `LongPressDraggable<int>` + `DragTarget<int>` karena `ReorderableGridView` belum ada. Keduanya menandai dirty; Inspeksi menghitung ulang `composite`.
- Penandatanganan rilis: MSIX memakai sertifikat self-signed bawaan `msix` (`sign_msix: true`, publisher `CN=TAPAS`); sertifikat `.cer` ikut di-release agar user bisa trust. Android memakai keystore release baru (`android/app/upload-keystore.jks`, alias `upload`) dengan kredensial di `android/key.properties` (gitignore); `build.gradle.kts` memuatnya lewat `Properties`. `storeFile` memakai forward slash karena `Properties.load` menginterpretasi backslash sebagai escape.
- `checkForUpdate` tidak lagi dibatasi Windows: Android mengambil aset `.apk`, Windows `.msix` dari Release yang sama.
- Master Lokasi/Unit tetap di SharedPreferences (61 unit/8 lokasi terlalu kecil untuk SQLite). `seedUnits()` dipicu manual lewat tombol **Isi Data Master**, dan kini menyisipkan 8 lokasi gabungan `UP3 ... & ULP TERSEBAR` di samping 8 lokasi dasar agar dropdown Lokasi Umum SLA langsung terisi. `changed` terpisah dari `added` supaya penambahan lokasi saja tetap tersimpan.
- Print tidak lagi memakai `Printing.layoutPdf`/`directPrintPdf` sama sekali: printer USB lokal jalan tapi printer jaringan kantor menggantung di native `CreateDC`/`StartDoc` (timeout pun tidak menyelamatkan native call). `printPdfBytes` sekarang hanya `_openPdfForManualPrint`: tulis byte ke file sementara + `openFileWithOs` + SnackBar. Printer jaringan sepenuhnya ditangani viewer Windows.
- Status SLA: form SLA dulu tidak pernah menyetel `isFinalized`, sehingga daftar selalu "Draft". Tombol Simpan kini menampilkan dialog Draft/Selesai; `_saveInner({required bool finalize})` menyetel field sebelum `saveAll()`. Jalur "Simpan draft pekerjaan" pada dialog keluar memanggil `_saveDraftDirect()` agar tidak memunculkan dialog pilihan.
- Footer sidebar diberi padding kiri 10 agar sejajar dengan kotak toggle Tampilan.
- Tampilan kertas preview mereplikasi `PdfPreviewPage` dari `printing` (bukan import private `src`): Container putih + `BoxShadow(offset(0,3), blurRadius 5)`, margin L/R ~20, atas 8, bawah 12, `AspectRatio` dari raster, `Image(fit: BoxFit.cover)`. Raster langsung tetap dipakai untuk kontrol penuh atas urutan & loading.
- Footer sidebar hanya satu baris `v{version} · © TAPAS`; deskripsi halaman tidak ditaruh di sidebar karena tiap halaman sudah punya judul/deskripsi sendiri.
- Identitas aplikasi: satu aset `assets/images/logo_tamesti.png` dipakai untuk logo sidebar, ikon PDF, `app_icon.ico` Windows (multi-resolusi), dan `ic_launcher.png` Android per density. Tidak menambah dependency `flutter_launcher_icons`; generate ikon sekali lewat PIL.
- Sidebar: menu Evidence SLA Bulanan ditambahkan (navigasi sudah ada di `_navigateMacMenu`). Kontrol Tampilan dipindah ke bawah `Spacer`; versi ditampilkan dari konstanta bersama `appVersion` di `lib/version.dart`. Update otomatis: build Windows MSIX + pengecek GitHub Releases `dhylo/tapas-release` saat startup (dialog Unduh/Nanti); repo rilis sengaja dipisah dari repo source. MSIX tidak di-sign (`sign_msix: false`) agar build tidak butuh Signtool — perlu sideload/kebijakan Windows untuk install.
- Label "A4" di preview dihapus karena menyesatkan; ukuran kertas tetap dihitung dari raster.
- `Printing.raster` memakai indeks halaman **0-based** (`pages: [0,1]` = halaman 1–2 menurut README `printing`). Kode sebelumnya mengirim `[pageIndex+1]`, sehingga halaman 1 hilang di preview Inspeksi maupun SLA dan halaman berikutnya kosong. Sekarang `pages: [_pageIndex]`.
- Hitungan halaman: regex `/Type /Page(?!s)` menghitung dobel pada PDF hasil tanda tangan (incremental update menulis ulang objek). Dedup dengan nomor objek terdekat (`(\d+) 0 obj` sebelum match) → terverifikasi 1 halaman untuk PDF uji dan 10 untuk PDF contoh.
- Preview raster dinaikkan ke 120 dpi; ukuran kertas diambil dari `PdfRaster.width/height` (dibatasi lebar 920), label A4 dihapus. Export/Print/Bagikan tetap memakai byte asli, tidak dipengaruhi dpi preview.
- `_cardPalette` untuk `ThemeMode.system` memakai `MediaQuery.platformBrightness` — `Theme.of(context).brightness` terbukti bisa tidak sinkron dengan sidebar pada mode Sistem.
- `PdfPreview` akhirnya dibuang dari `_ZoomablePdfPreview` karena berulang kali macet saat pindah halaman. Raster langsung: `Printing.raster(bytes, pages: [pageIndex], dpi: 120)` → `toPng()` → `MemoryImage`. `_rasterToken` membatalkan hasil lama; `cacheKey` (dari `_rev` Inspeksi) memicu raster ulang saat byte PDF berubah (TTD di-toggle).
- Zoom focal point: wheel/Ctrl+scroll memakai `PointerScrollEvent.localPosition`, pinch ditangani `InteractiveViewer` (sudah focal-aware). Tombol/slider sengaja memakai pusat viewport (`RenderBox.size.center`) agar prediktabel, bukan posisi mouse terakhir.
- Warna kartu: `Theme.of(context).colorScheme.surface` terbukti bisa bertabrakan dengan sidebar saat mode diganti. Helper `_cardPalette(context)` membaca `MacThemeScope.mode` dan memetakan Terang→`surfaceLight/textLight`, Gelap→`surfaceDark/textDark`, Sistem→brightness. Semua kartu daftar memakai helper yang sama.
- Model preview diubah ke pola viewer PDF umum: zoom di atas (persentase + slider + tombol), navigasi di bawah (first/prev/`n/total`/next/last), swipe sebagai shortcut. Print/Bagikan naik ke header supaya kanvas bersih.
- `PdfPreview` tidak di-remount lewat `ValueKey(pageIndex)` lagi (remount menyebabkan loading macet). Cek source `printing`: `PdfPreview.didUpdateWidget` membuat `PdfPreviewData` baru ketika referensi `build` berubah, dan `PdfPreviewCustom.didUpdateWidget` lalu me-raster. Jadi `_goToPage()` membuat closure `build` baru + menaikkan token; `pages: [n]` tetap dipakai.
- Gambar halaman memakai `BoxFit.contain` dengan rasio dari `PdfPreviewPageData.aspectRatio` (bukan `fill`) agar tidak gepeng.
- Warna: `Theme(data: macLightTheme())` pada preview dihapus, overlay memakai `colorScheme.surface/onSurface`, judul kartu memakai `onSurface` eksplisit — mengatasi teks putih di kartu putih saat mode gelap.
- Preview PDF hanya meraster satu halaman: jumlah halaman dihitung dari byte PDF dengan regex `/Type\s*/Page(?!s)` (verified pada PDF hasil aplikasi & contoh), lalu `PdfPreview(pages: [_pageIndex+1])`. `ValueKey` memasukkan `pageCount` + `pageIndex` supaya `PdfPreviewCustom.didUpdateWidget` benar-benar raster ulang saat pindah halaman (dia tidak memantau perubahan `pages`). Sebelum jumlah halaman diketahui, tampilkan spinner agar tidak pernah meraster semua halaman.
- Navigasi halaman: `GestureDetector.onHorizontalDragEnd` (swipe) + tombol `‹/›`. `InteractiveViewer.panEnabled = _scale > 1` supaya geser pada skala 1× dipakai pindah halaman, bukan pan; ganti halaman mereset zoom.
- Bug zoom scroll: `InteractiveViewer` Flutter memang mengubah `PointerScrollEvent` mouse menjadi zoom apa pun status Ctrl (`scaleChange = exp(-dy / scaleFactor)`). `scaleFactor: 1e9` menetralkan perilaku itu tanpa memengaruhi pinch (dok Flutter: scaleFactor hanya untuk pointer scroll), sehingga hanya handler Ctrl+scroll milik kita yang zoom.
- Perbaikan exception edit Master Lokasi: `Container(decoration: BoxDecoration(color:...)) + ListTile` memicu assertion Flutter karena `ListTile` melukis background/splash di `Material` terdekat yang tertutup `DecoratedBox`. Diganti `Card(color/surfaceTintColor/elevation:0/shape: RoundedRectangleBorder(side:...))` pada daftar SLA, Inspeksi, PIC, dan Staff — tampilan sama, tapi `Card` adalah `Material`.
- `editLocation()` dan `selectUnit()` dulu memanggil `controller.dispose()` tepat setelah `showDialog` kembali, saat `TextField` masih dalam fase dispose → `TextEditingController was used after being disposed` + `_dependents.isEmpty` (efek lanjutan). Controller sekarang dibuat di `initState()` `_LocationDialog` / `_UnitPickerDialog` dan di-dispose di `dispose()` widget, mengikuti pola `_UnitDialog`/`_PicDialog`/`_StaffDialog` yang sudah ada.
- Lokasi Umum SLA memakai dropdown `store.locations` (Master Lokasi yang sudah berelasi ke Unit via `locationId`), dengan sentinel `Lainnya...` + TextField untuk input di luar master. Lokasi tersimpan tetap berupa string, jadi SLA lama yang nama lokasinya tidak ada di master otomatis tampil sebagai `Lainnya...` tanpa kehilangan data. Tombol pintasan membuka `LocationPage` untuk menambah opsi gabungan (mis. `UP3 BULUKUMBA & ULP TERSEBAR`).
- Bug preview: `HardwareKeyboard.instance.isControlPressed` bisa nyangkut `true` setelah shortcut Ctrl+V, sehingga scroll biasa memicu zoom. Diganti status `_ctrlHeld` yang hanya diubah oleh `KeyDown/Repeat`/`KeyUp` Control kiri/kanan via `Focus.onKeyEvent`, direset saat fokus hilang; scroll tanpa Ctrl kini murni menggulir.
- Tampilan preview: setiap halaman dibungkus container putih + shadow di atas latar abu-abu (`#D9DDE3`) menyerupai kertas, gambar halaman `BoxFit.fill` mengikuti rasio A4.
- Preview PDF SLA & Inspeksi memakai widget bersama `_ZoomablePdfPreview` (`PdfPreview.builder` + `pagesBuilder`). `InteractiveViewer` memberi pinch zoom (Android) dan zoom around-center; desktop memakai `Listener.onPointerSignal` + `HardwareKeyboard.isControlPressed` untuk Ctrl+scroll (faktor 1,12, clamp 1–5). Saat Ctrl ditekan, scroll biasa dimatikan. Toolbar bawaan dimatikan (`useActions: false`) agar tidak ada dua sistem zoom; Print/Share dibuat sendiri lewat `Printing.layoutPdf`/`Printing.sharePdf`.
- Lag preview ditekan: `RepaintBoundary`, `shouldRepaint: false`, `dpi: 90` tetap, `build` selalu mengembalikan byte yang sudah di-cache, dan daftar halaman memakai `ListView.builder`. Preview Inspeksi tetap di-key dengan `_rev` agar berubah saat TTD di-toggle.
- Ctrl+V SLA: `FocusNode` khusus halaman dipindahkan ke point saat kartu/tombol point disentuh, sehingga shortcut tidak dikonsumsi `TextField` lokasi. `_activePointIndex == null` → SnackBar, bukan fallback ke point 0 (mencegah salah paste).
- Form SLA memakai `PopScope(canPop: !_dirty.value)` + `ValueListenableBuilder` agar tombol back/menu tidak meninggalkan pekerjaan tanpa konfirmasi. Dialog 3 aksi: Ya = buang & keluar, Tidak = tetap di form, Simpan draft pekerjaan = `_saveInner()` (draft) lalu keluar. Validasi lokasi kosong tetap menghalangi keluar.
- Judul kartu SLA = `EVIDENCE SLA {LOKASI} {BULAN} {TAHUN}`; deskripsi = `updatedAt - Draft/Selesai`. Memakai `updatedAt` daripada menambah `createdAt` (tidak perlu migrasi data lama).
- PDF SLA: point `noActivity` mengikuti aturan point tanpa foto — berurutan digabung per halaman (maks 4 point untuk menghindari overflow), label biru `#5B9BD5` (warna biru terdeteksi di PDF contoh) ditampilkan sekali per halaman, bukan sekali per point.
- Foto ganjil SLA: sel kosong di baris terakhir dimanfaatkan dengan menaruh satu foto lebar penuh baris (523 pt), tinggi proporsional dari `pw.MemoryImage.width/height`, di-clamp ke sisa ruang halaman (140–400 pt). Tetap `BoxFit.contain` tanpa crop.
- Layout PDF SLA mengikuti `OUTPUT CONTOH EVIDENCE SLA.pdf` (diukur presisi via `pypdf`/`pymupdf`, 10 halaman A4): tidak ada halaman judul terpisah; judul `EVIDENCE SLA BULAN ...` di baris pertama halaman 1; semua teks `Calibri-Bold` 18 pt → dipakai `PdfGoogleFonts.carlitoBold()` (padanan metrik Calibri) yang di-cache statis; header center dengan baseline berspasi 31,7 pt; baris lokasi `'LOKASI ...'` tanpa titik dua.
- Grid foto SLA mengikuti contoh: 2 kolom × 3 baris, sel 259×194 pt, gap 5 pt, margin 36 pt, `BoxFit.contain` (sesuai keputusan user: foto tidak boleh di-crop). Form masih mengizinkan 12 foto/point; foto ke-7+ ditaruh di halaman lanjutan dengan header `POINT n` + `LOKASI` diulang (keputusan user, paling faithful ke contoh).
- Alur halaman SLA: point berfoto / `noActivity` selalu buka halaman baru; point tanpa foto yang berurutan digabung dalam satu halaman (contoh POINT 2 + POINT 3 di halaman 2). Point tanpa foto tidak menampilkan `BELUM ADA FOTO` (keputusan user) — hanya header + lokasi.
- `TIDAK ADA KEGIATAN`: teks polos `#252525` 18 pt center vertikal (bukan kotak border merah). Foto tetap byte-for-byte tanpa kompresi.
- Performa: `AppStore.busy` adalah `ValueNotifier<int>`; `runBusy()` tidak memanggil `notifyListeners()` supaya tema/AnimatedBuilder tidak ikut rebuild. Overlay mendengarkan `busy` lewat `ValueListenableBuilder` di `MaterialApp.builder`.
- Performa: cache byte foto di `ImageStorage` dibatasi 32 entri (Least-recently inserted dihapus). Hash sama = byte sama (sha256), jadi aman. Pemeriksaan `loadImageFilename()` dihapus dari `buildPdf()`/`_renderPdf()` SLA karena `loadImage()` sudah menangani file tidak ada menjadi byte kosong.
- Performa: font SLA (`interRegular`, `interBold`) disimpan di field statis `_SlaPdfPageState` dengan `??=`. Foto tetap ditanam byte-for-byte (user mensyaratkan kualitas asli), jadi ukuran PDF tidak dikompres.
- Loading feedback: `AppStore.runBusy()` memakai counter (bukan bool) supaya aman bertingkat; `App.build` menaruh `_BusyOverlay` lewat `MaterialApp.builder` agar `Theme.of`/`MediaQuery` tersedia. `saveAll()` dibungkus `runBusy` sehingga semua proses simpan otomatis menampilkan overlay. Aksi cepat memakai spinner inline + tombol disabled.
- SnackBar Simpan PDF memakai `duration: const Duration(seconds: 3)` supaya tidak menempel permanen.
- Badge daftar Inspeksi: bukan kartu dua baris, melainkan pill kompak di posisi `subtitle` ListTile (`lokasi • tanggal • n temuan`), rounded 99, `colorScheme.primary` dengan alpha 0.10, teks 10 pt tebal, `maxLines: 1` + ellipsis. Pill status SELESAI/DRAFT di trailing tetap dipertahankan.
- Evidence SLA Bulanan memakai model terpisam (`SlaEvidence` → `SlaPoint`), bukan `Inspection`, agar 11 judul point bersifat tetap.
- Evidence SLA run `noActivity` berurutan → 1 halaman dengan header diskalakan agar muat; poin kosong tanpa centang → 1 halaman sendiri tanpa label.
- Judul point tidak bisa diubah user; yang bisa diedit: lokasi, bulan, status "Tidak ada kegiatan", dan foto.
- Toggle "Tidak ada kegiatan" memakai checkbox manual (bukan deteksi otomatis dari foto kosong).
- PDF SLA: 1 point = 1 halaman A4, total 11 halaman + 1 halaman judul.
- Foto per point dibatasi 12; upload ke-13 ditolak. `combineImagesToGrid()` lama (maks 9) tetap dipakai inspeksi, tidak disentuh.
- Upload foto tersedia lewat 3 jalur yang semuanya masuk ke helper `_addPhotoBytes()`: file picker, paste (`Pasteboard.image` + `Ctrl/Cmd+V`), drag & drop (`DropTarget`).
- `FilePicker.platform.pickFiles()` wajib `withData: true`; tetap ada fallback baca `File(file.path!)` karena desktop bisa mengembalikan `bytes == null`.
- Foto PDF harus byte-for-byte: tanam `pw.MemoryImage(byteAsli)` langsung, **tanpa** `combineImagesToGrid()` / `img.encodePng()` / `encodeJpg`. `pdf` otomatis menanam JPEG apa adanya (`JpegDecoder().isValidFile()`), sehingga foto clipboard yang gagal di-decode oleh package `image` tetap tampil.
- Print memakai tombol bawaan `PdfPreview`; tombol Print di toolbar/navbar SLA dihapus (duplikat).
- Grid SLA memakai `buildSlaPhotoGridWidget()` (widget PDF), bukan fungsi raster: tinggi 6,85 cm (≤6 foto, 2×3) atau 4,50 cm (7–12 foto, 3×4), margin narrow 1,27 cm, foto pertama/terakhir rapat margin, sisa satu foto selebar 2/3 baris atas.
- Semua output PDF (inspeksi & SLA) dipaksa A4 lewat `pageFormat` dan `initialPageFormat: PdfPageFormat.a4`.
- `buildPdf()` inspeksi membangun grid dari byte asli `data.images`; `compositeImage` tersimpan hanya dipakai sebagai fallback. Ini mencegah halaman dokumentasi kosong akibat composite stale/invalid maupun decoder `image` yang gagal pada foto clipboard.
- Grid inspeksi portrait: 2 foto = 1 baris × 2, 3 foto = 1 baris × 3, 4 foto = 2 + 2, 5 foto = 3 + 2, ≥6 foto = 3 per baris. Campuran 2 portrait + 1 landscape = 2 atas + 1 bawah. Landscape ≤3 foto = 1 baris. Susunan 1 foto per baris (percobaan sebelumnya) dibuang karena membuat foto portrait jadi kecil dan samping penuh putih; berdampingan membuat foto lebih besar walaupun kotak grid jadi lebih pendek. Gap tetap 1 cm (28,35 pt) tidak ikut diskalakan; aspect dari `pw.MemoryImage.width/height` tanpa decode ulang; tinggi kotak grid mengikuti konten aktual.
- Aturan portrait/lebar natural hanya untuk Inspeksi. SLA tetap memakai aturan Word (2×3 @6,85 cm / 3×4 @4,50 cm, sisa 2/3).
- Nama file PDF SLA: `EVIDENCE SLA BULAN {BULAN} {TAHUN}.pdf`. Auto-increment folder internal dihapus — simpan kini lewat `saveFile(bytes:)` dengan dialog folder (desktop) / storage app (mobile), ekstensi `.pdf` dipaksa setelah dialog, SnackBar 3 detik + tombol Buka.
- Helper `openFileWithOs(path)` (top-level) dipakai bersama Inspeksi & SLA agar tidak duplikat `Process.start` per platform.
- Daftar SLA: kartu + pill `lokasi • bulan • n point`; pencarian cocokkan lokasi & `bulanLabel`, filter periode memakai key `YYYY-MM` dari data yang ada.
- Form SLA: lokasi hanya di level laporan. Tombol tambah membuat evidence dengan `lokasi: ''` (tanpa modal); `_save()` dan `_generatePdf()` menolak lokasi kosong, dan `_generatePdf()` menyalin nilai controller ke `_evidence.lokasi` sebelum preview. Field `lokasi` per point dihapus total dari `SlaPoint`/JSON karena belum ada data lama yang perlu dimigrasi; PDF memakai `widget.data.lokasi`. Upload dibungkus `runBusy`; hapus foto perlu konfirmasi.
- Simpan PDF inspeksi: serahkan penulisan ke `FilePicker.platform.saveFile(bytes: _currentBytes)`. `Uri.parse(result)` tidak dipakai karena path Windows (`C:\...`) terbaca sebagai scheme URI; `bytes` juga wajib di Android/iOS. Auto-increment inspeksi dihapus — overwrite dikonfirmasi dialog desktop. Tombol "Buka" hanya muncul jika file hasil nyata ada (tidak ada di `content://` Android).
- Windows `saveFile` tidak menyetel `lpstrDefExt`, jadi nama yang diketik user tanpa `.pdf` disimpan tanpa ekstensi. Setelah dialog, jika `p.extension(result) != '.pdf'`, file direname ke `.pdf` (dengan suffix ` 2`, ` 3` bila bentrok); SnackBar memakai nama final.
- Tombol "Buka" memakai `Process.start` ke aplikasi default OS, bukan `File.open()` (`dart:io` `File.open()` hanya membuka `RandomAccessFile`, jadi tidak ada aksi yang terlihat). Perlu `dart:io` sudah di-import; tanpa `url_launcher`.

## v0.3.0-alpha

- Grid PDF adaptif: ukuran sel mengikuti foto terbesar, batas 900×675, gap 20/16.
- Foto disimpan sebagai file hash-based di app storage (byte-for-byte dari sumber).
- Render PDF: satu grid tunggal (bukan per-foto), muat semua foto 1 halaman A4.
- `ImageStorage.saveImage()` return hash SHA256, bukan URI.
- `flutter analyze` dan `flutter test` wajib sebelum commit.
- Tambah test unit di `test/report_test.dart`, test PDF signing di `test/pdf_sign_test.dart`.
- Tombol "Simpan PDF" di preview, nama format `INSPEKSI BUJP $UNIT $BULAN TAHUN`.
- Auto-increment nama jika sudah ada (` 2`, ` 3`, ...).
- Export nama file sanitasi karakter terlarang (Windows/Android).
- File picker native (Windows/Android SAF), tidak perlu izin storage ekstra.

## v0.2.0-alpha

- UI restyle penuh tanpa custom window chrome.
- Font Inter dibundle sebagai asset lokal.
- `ThemeMode.system` dengan tema light/dark macOS.
- Sidebar kiri 220px + toolbar 52px; navigasi tetap memakai `MaterialPageRoute`.
- Logika dan layout PDF `pw.*` tidak disentuh.

## v0.1.2-alpha

- Default scale TTD: `0.75` (slider 50%–115%).
- Slider memakai `divisions: 13` dan label persen.
- `_sigLayoutVersion = 9` agar layout posisi lama kembali ke default aman.
- Area garis bantu mencakup batas drag penuh: 33 pt di atas slot hingga 18 pt overlap nama.

## v0.1.1-alpha

- `_loadSavedSigPosition()` dibuat sebagai fungsi tunggal untuk memuat `(sigW, sigX, sigY)` dari data tersimpan atau default.
- `_enterEditMode()` selalu baca ulang posisi dari data → Batal otomatis revert posisi ke yang disimpan.
- `_cacheSignature()` dipindah sebelum `setState()` untuk menghindari 1 frame overlay kosong.
- `sigMoveH.clamp(1.0, double.infinity)` dipertahankan sebagai guard pembagi nol (defensif).
- `pubspec.yaml` versi naik ke `0.1.1-alpha+1`.
- `CHANGELOG.md` tambah entri v0.1.1-alpha.

## v0.1.0-alpha

- `_sigLayoutVersion = 8` (naik dari 6)
- `_sigOverlapPt = 18.0`, `_sigUpPt = 33.0`
- `sigMoveH` tanpa clamp tambahan (clamp hanya sebagai guard pembagi nol)
- Tombol Upload TTD/Stempel di toolbar preview (bukan editor terpisah)
- `canChangeOrientation: false`, `canDebug: false`
- Variabel `_rasterWidthPx`, `_rasterHeightPx` dihapus (unused)
- `_rasterizePage1()` tanpa hitung raster px
- `_buildPageSigEditor()` pakai `TransformationController` + `LayoutBuilder` + `InteractiveViewer`
- Child `InteractiveViewer`: `SizedBox(_pdfPageW, _pdfPageH)` (koordinat poin)
- Drag delta langsung dipakai tanpa `/ zoom`
- `_loadSavedSigPosition()` rumus baru (parsing `sigAbsolute && sigPosV2 && sigLayoutVersion >= 8`)
- `_cacheSignature()` sebelum `setState` di `_enterEditMode()`
- `_txCtrl.value = Matrix4.identity()` di `_enterEditMode()`
- `Margin` dihapus dari `_buildPageSigEditor()` (unused)
- `_sigBytes`, `_sigAspect` cache PNG (hitung sekali)
- `_defaultSignatureY()` parameter tambah `sigScale`
- `sigY` di PDF fallback ke `_defaultSignatureY(data.signature, sigScale)`
- Label AppBar: `'Atur Posisi TTD'` (hapus `• build 8`)

## Rationale

- Layout slot fixed (225×102 pt), TTD relative 0–1, drag delta poin
- Raster 1:1 mapping dengan `BoxFit.fill` + `SizedBox(poin, poin)`
- Transform API baru untuk kompatibilitas Flutter modern
- Batal revert wajib karena state editor (posisi) terpisah dari state tersimpan
