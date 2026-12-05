# HANDOFF

## Cabang saat ini
`work/v0.5.0-sign` (v0.4.0-alpha tertunda)

## Commit terbaru
`feat(sla): evidence SLA bulanan, 3-mode photo upload, print PDF (v0.4.0-alpha)` (v0.4.0-alpha)

## Tag
`v0.3.0-alpha` → `v0.4.0-alpha` (tag tertunda)

## Status
- ✅ Merge `work/sig-editor-fix` → `main` done
- ✅ `sigLayoutVersion = 9` (reset data lama ke default aman)
- ✅ `_sigDefaultScale = 0.75`
- ✅ Garis bantu editor menunjukkan area drag penuh (33 pt up)
- ✅ Evidence SLA Bulanan: model terpisah, 11 point tetap, PDF 12 halaman
- ✅ Upload foto: picker + paste (Ctrl/Cmd+V) + drag & drop, maks 12/point
- ✅ Grid SLA A4 (2×3 @6,85 cm / 3×4 @4,50 cm, sisa 2/3); print bawaan preview; render lossless seperti inspeksi
- ✅ `flutter analyze`: 0 error (13 info lama)
- ✅ `flutter build apk --debug`: berhasil
- ⏳ Uji manual UI: upload → preview → print → save

## Perubahan file (v0.1.1-alpha)
- `lib/main.dart`: `_loadSavedSigPosition()`, drag delta poin, `_cacheSignature()` sebelum `setState`
- `pubspec.yaml`: `version: 0.1.1-alpha+1`
- `CHANGELOG.md`: entri `v0.1.1-alpha`
- `docs/`: memori proyek lengkap

## Konfigurasi
- `devtools_options.yaml`: telah di-commit
- `OUTPUT CONTOH INSPEKSI BULANAN.pdf`: output referensi

## Konvensi commit
- Format: `<type>(sig): <deskripsi> (<tag>)`
- Tag: `vX.X.X-alpha`
- Batal otomatis revert karena `_enterEditMode()` selalu baca ulang posisi dari data

## Pola penjaga
- `sigMoveH.clamp(1.0, double.infinity)` dipakai di drag handler untuk mencegah pembagi nol (defensif, bukan bug).
