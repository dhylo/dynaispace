# AGENTS

## Proyek ini
Aplikasi Flutter desktop/mobile untuk laporan inspeksi dengan fitur tanda tangan digital.

## Stack
- Flutter SDK ^3.13.3
- `pdf ^3.11.3`, `printing ^5.14.2`, `image ^4.2.0`

## Posisi TTD
- `sigX`, `sigY` (0–1) — posisi relatif terhadap slot
- `sigW` (0.5–1.15) — skala terhadap ukuran dasar
- `sigLayoutVersion = 8`

## Nilai layout
- Slot: 225×102 pt
- Area drag: 225×141 pt (33 pt ke atas, 18 pt tumpang tindih)
- Dasar TTD: 90 pt di bawah bagian atas slot

## Mode editor
- Pratinjau PDF halaman 1 tanpa TTD
- Hamparan TTD + nama
- `InteractiveViewer` untuk zoom/geser
- Toolbar: Unggah/Ganti File, Reset, Batal, Simpan

## Konvensi commit
- Format: `<type>(sig): <deskripsi> (<tag>)`
- Tag: `vX.X.X-alpha`
- Batal otomatis mengembalikan karena `_enterEditMode()` selalu membaca ulang posisi dari data
