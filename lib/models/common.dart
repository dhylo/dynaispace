// Helper bersama untuk model data DynaiSpace.

String clean(String? input) => (input ?? '')
    .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

String cleanMultiline(String? input) =>
    (input ?? '').replaceAll('\r', '').trim();

String locationIdForName(String name) {
  final slug = clean(name)
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  return 'location_${slug.isEmpty ? 'general' : slug}';
}

const slaPointTitles = <String>[
  'PELAKSANAAN KEGIATAN PENGAMANAN (PATROL CHECK)',
  'PENGAMANAN KEGIATAN KHUSUS AREA PLN',
  'PENGAMANAN KEGIATAN KHUSUS DILUAR AREA PLN',
  'KEGIATAN VERIFIKASI BUKU TAMU LOBBY',
  'KEGIATAN VERIFIKASI BUKU TAMU (PELAYANAN)',
  'BERITA ACARA FORCE MAJURE',
  'LAPORAN KENDARAAN KELUAR MASUK',
  'SIMULASI TANGGAP DARURAT',
  'KEBUGARAN / BINJAS',
  'PEMERIKSAAN INSTALASI DAN PINTU',
  'PENGAWASAN & PEMANTAUAN CCTV',
];

const slaDefaultLocation = 'UP3 PINRANG & ULP TERSEBAR';
const customLocationValue = '__custom_location__';
