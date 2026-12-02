import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:flutter/gestures.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image/image.dart' as img;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:cross_file/cross_file.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:window_manager/legacy.dart';

import 'package:qr_flutter/qr_flutter.dart';

import 'l10n/app_strings.dart';
import 'ui/mac_theme.dart';
import 'ui/mac_tokens.dart';
import 'ui/mac_widgets.dart';
import 'signing.dart';
import 'update_service.dart';


const navy = Color(0xFF12345B);
const blue = Color(0xFF1D70B8);

const _pdfSigSlotW = 225.0;
const _pdfSigSlotH = 102.0;
// Fixed name position inside signature slot. Signature moves above it.
const _sigNameTop = 84.0;
const _sigFooterH = 140.0;

const _pdfPageW = 595.28;
const _pdfPageH = 841.89;
const _pdfPagePadLeft = 42.0;
const _pdfPagePadTop = 35.0;
const _pdfPagePadRight = 42.0;
const _pdfContentW = _pdfPageW - _pdfPagePadLeft - _pdfPagePadRight;

// Warna kartu diambil eksplisit dari mode Tampilan, bukan Theme.of(context),
// agar tidak terbalik saat user berganti Terang/Gelap.
({Color bg, Color onSurface, Color onVariant, Color outline}) _cardPalette(
  BuildContext context,
) {
  final mode = MacThemeScope.of(context).mode;
  final light = switch (mode) {
    ThemeMode.light => true,
    ThemeMode.dark => false,
    // Sistem: baca brightness platform, bukan Theme.of(context) yang bisa
    // berbeda dengan tema yang dipakai sidebar/jendela.
    ThemeMode.system =>
      MediaQuery.of(context).platformBrightness == Brightness.light,
  };
  return (
    bg: light ? MacColors.surfaceLight : MacColors.surfaceDark,
    onSurface: light ? MacColors.textLight : MacColors.textDark,
    onVariant: light ? MacColors.secondaryLight : MacColors.secondaryDark,
    outline: light ? MacColors.separatorLight : MacColors.separatorDark,
  );
}

double _pdfRowHeight(int findingCount) {
  return findingCount <= 3 ? 108.0 : (324.0 / findingCount).clamp(48.0, 108.0);
}

double _signatureFooterTop(int findingCount) {
  // Fixed heights of page-1 content above the footer block.
  return _pdfPagePadTop +
      36.0 +
      18.0 +
      24.0 +
      14.0 +
      25.0 +
      findingCount * _pdfRowHeight(findingCount) +
      12.0 +
      12.0 +
      112.0 +
      24.0;
}

/// Signature slot position in PDF points. Same layout used by editor marker.
double _signatureSlotTop(int findingCount) {
  return _signatureFooterTop(findingCount) + 33.0;
}

double _signatureSlotLeft() {
  final rightColLeft = _pdfPagePadLeft + _pdfContentW * 5 / 9;
  final rightColW = _pdfContentW * 4 / 9;
  return rightColLeft + (rightColW - _pdfSigSlotW) / 2;
}

const _seedUnitData = <List<String>>[
  ['Kantor UID', 'UID SULSELRABAR'],
  ['Gudang Hertasning', 'UID SULSELRABAR'],
  ['Gudang Sungguminasa', 'UID SULSELRABAR'],
  ['Kantor SPI', 'UID SULSELRABAR'],
  ['Mess Bontoramba', 'UID SULSELRABAR'],
  ['Rujab UID', 'UID SULSELRABAR'],
  ['Kantor UP3 Bulukumba', 'UP3 BULUKUMBA'],
  ['Gudang/Rujab UP3 Bulukumba', 'UP3 BULUKUMBA'],
  ['Jampea (PLTD Kembang Ragi)', 'UP3 BULUKUMBA'],
  ['ULP Selayar', 'UP3 BULUKUMBA'],
  ['ULP Bantaeng', 'UP3 BULUKUMBA'],
  ['ULP Jeneponto', 'UP3 BULUKUMBA'],
  ['ULP Kalumpang', 'UP3 BULUKUMBA'],
  ['ULP Panrita Lopi', 'UP3 BULUKUMBA'],
  ['ULP Sinjai', 'UP3 BULUKUMBA'],
  ['ULP Tanete', 'UP3 BULUKUMBA'],
  ['Kantor UP3 Makassar Selatan', 'UP3 MAKASSAR SELATAN'],
  ['Rujab UP3 Makassar Selatan', 'UP3 MAKASSAR SELATAN'],
  ['ULP Panakkukang', 'UP3 MAKASSAR SELATAN'],
  ['ULP Kalebajeng', 'UP3 MAKASSAR SELATAN'],
  ['Kantor UP3 Makassar Utara', 'UP3 MAKASSAR UTARA'],
  ['ULP Malino', 'UP3 MAKASSAR SELATAN'],
  ['ULP Mattoanging', 'UP3 MAKASSAR SELATAN'],
  ['ULP Sungguminasa', 'UP3 MAKASSAR SELATAN'],
  ['ULP Takalar', 'UP3 MAKASSAR SELATAN'],
  ['ULP Maros', 'UP3 MAKASSAR UTARA'],
  ['Gudang Kalukuang', 'UP3 MAKASSAR UTARA'],
  ['Rujab UP3 Makassar Utara', 'UP3 MAKASSAR UTARA'],
  ['ULP Daya', 'UP3 MAKASSAR UTARA'],
  ['ULP Pekkabata', 'UP3 PINRANG'],
  ['ULP Karebosi', 'UP3 MAKASSAR UTARA'],
  ['ULP Pangkep', 'UP3 MAKASSAR UTARA'],
  ['ULP Majene', 'UP3 MAMUJU'],
  ['ULP Mamasa', 'UP3 MAMUJU'],
  ['ULP Pasangkayu', 'UP3 MAMUJU'],
  ['ULP Polewali', 'UP3 MAMUJU'],
  ['ULP Wonomulyo', 'UP3 MAMUJU'],
  ['Kantor UP3 Pare-Pare', 'UP3 PAREPARE'],
  ['Gudang Lawawoi', 'UP3 PAREPARE'],
  ['Gudang Pangsid', 'UP3 PAREPARE'],
  ['ULP Barru', 'UP3 PAREPARE'],
  ['ULP Mattirotasi', 'UP3 PAREPARE'],
  ['ULP Pajalesang', 'UP3 PAREPARE'],
  ['ULP Pangsid', 'UP3 PAREPARE'],
  ['ULP Rappang', 'UP3 PAREPARE'],
  ['ULP Tanrutedong', 'UP3 PAREPARE'],
  ['ULP Watansoppeng', 'UP3 PAREPARE'],
  ['Kantor UP3 Pinrang', 'UP3 PINRANG'],
  ['ULP Enrekang', 'UP3 PINRANG'],
  ['ULP Kariango', 'UP3 PINRANG'],
  ['ULP Lakawan', 'UP3 PINRANG'],
  ['ULP Watang Sawitto', 'UP3 PINRANG'],
  ['Kantor UP3 Watampone', 'UP3 WATAMPONE'],
  ['Gudang Logistik', 'UP3 WATAMPONE'],
  ['Rujab UP3 Watampone', 'UP3 WATAMPONE'],
  ['ULP Hasanuddin', 'UP3 WATAMPONE'],
  ['ULP Paria', 'UP3 WATAMPONE'],
  ['ULP Sengkang', 'UP3 WATAMPONE'],
  ['ULP Patangkai', 'UP3 WATAMPONE'],
  ['ULP Tellu Boccoe', 'UP3 WATAMPONE'],
  ['ULP Uloe', 'UP3 WATAMPONE'],
];

final dates = DateFormat('dd/MM/yyyy');
final fullDates = DateFormat('EEEE, dd MMMM yyyy', 'id_ID');

// Helper sanitasi teks
String _clean(String? input) => (input ?? '')
    .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

String _cleanMultiline(String? input) =>
    (input ?? '').replaceAll('\r', '').trim();

int compareInspectionsForList(Inspection a, Inspection b) {
  if (a.isFinalized != b.isFinalized) {
    return a.isFinalized ? 1 : -1;
  }
  return b.updatedAt.compareTo(a.updatedAt);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await windowManager.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = AppStore(prefs);
  await store.load();

  // Load logo
  try {
    final byteData =
        await rootBundle.load('assets/images/dynaispace-logo-mark.png');
    store.logoBytes = byteData.buffer.asUint8List();
  } catch (e) {
    print('Error loading logo: $e');
  }

  // Load signer
  store.signer = await AppSigner.loadOrCreate(store.companyName);

  runApp(App(store: store));
}

class _MacScrollBehavior extends MaterialScrollBehavior {
  const _MacScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class App extends StatefulWidget {
  final AppStore store;
  const App({super.key, required this.store});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WindowListener {
  bool _isExiting = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.setPreventClose(true);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    if (_isExiting) return;
    _confirmExit();
  }

  Future<void> _confirmExit() async {
    final ctx = appNavigatorKey.currentContext;
    if (ctx == null) return;
    final confirmed = await showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        title: Text(tr('Keluar dari DynaiSpace?')),
        content: Text(tr('Semua perubahan yang belum disimpan akan hilang.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(tr('Keluar')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _isExiting = true;
      await windowManager.destroy();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) => MacThemeScope(
        mode: widget.store.themeMode,
        onChanged: widget.store.setThemeMode,
        reducedMotion: widget.store.reducedMotion,
        onReducedMotionChanged: widget.store.setReducedMotion,
        child: StoreScope(
          store: widget.store,
          child: LocaleScope(
            locale: widget.store.locale,
            child: MaterialApp(
              navigatorKey: appNavigatorKey,
              debugShowCheckedModeBanner: false,
              title: 'DynaiSpace',
              locale: AppLocale.flutterLocale,
              supportedLocales: const [
                Locale('id', 'ID'),
                Locale('en', 'US'),
              ],
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                GlobalWidgetsLocalizations.delegate,
                ...GlobalCupertinoLocalizations.delegates,
              ],
              scrollBehavior: const _MacScrollBehavior(),
              theme: macLightTheme(),
              darkTheme: macDarkTheme(),
              themeMode: widget.store.themeMode,
              home: const HomePage(),
              builder: (context, child) => Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  ValueListenableBuilder<int>(
                    valueListenable: widget.store.busy,
                    builder: (context, count, _) => count > 0
                        ? const Positioned.fill(child: _BusyOverlay())
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BusyOverlay extends StatelessWidget {
  const _BusyOverlay();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: Colors.black.withValues(alpha: 0.35),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 18,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 12),
              Text(tr('Memproses...'),
                style: TextStyle(fontSize: 13, color: colors.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _navigateMacMenu(BuildContext context, String value) {
  if (value == 'Beranda') {
    Navigator.of(context).popUntil((route) => route.isFirst);
  } else if (value == 'Inspeksi Bulanan') {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const InspectionListPage()),
      (route) => route.isFirst,
    );
  } else if (value == 'Evidence SLA Bulanan') {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SlaEvidenceListPage()),
      (route) => route.isFirst,
    );
  } else if (value == 'Pengaturan Master') {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MasterPage()),
      (route) => route.isFirst,
    );
  } else if (value == 'Verifikasi Dokumen') {
    showVerificationDialog(context);
  } else if (value == 'New Inspection') {
    final store = StoreScope.of(context);
    final now = DateTime.now();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InspectionFormPage(
          data: Inspection(
            id: now.millisecondsSinceEpoch.toString(),
            date: now,
            unitId: store.units.isNotEmpty ? store.units.first.id : '',
            findings: const [],
          ),
        ),
      ),
    );
  } else if (value == 'New SLA') {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SlaEvidenceFormPage()),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$value akan segera hadir.'),
        duration: const Duration(seconds: 4),
      ),
    );
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  }
}

String _locationId(String name) {
  final slug = _clean(name)
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  return 'location_${slug.isEmpty ? 'general' : slug}';
}

class Location {
  String id;
  String name;

  Location({required this.id, required String name}) : name = _clean(name);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Location.fromJson(Map<String, dynamic> json) {
    return Location(id: json['id'] as String, name: json['name'] as String);
  }
}

class Unit {
  String id;
  String name;
  String locationId;

  Unit({required this.id, required String name, required this.locationId})
    : name = _clean(name);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'locationId': locationId,
  };

  factory Unit.fromJson(Map<String, dynamic> json) {
    final legacyCode = _clean(json['code'] as String?);
    return Unit(
      id: json['id'] as String,
      name: json['name'] as String,
      locationId: (json['locationId'] as String?)?.trim().isNotEmpty == true
          ? json['locationId'] as String
          : _locationId(legacyCode),
    );
  }
}

class Staff {
  String id;
  String name;
  String position;
  String? signature; // base64 PNG

  Staff({
    required this.id,
    required String name,
    String position = '',
    this.signature,
  }) : name = _clean(name),
       position = _clean(position);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'position': position,
    'signature': signature,
  };
  factory Staff.fromJson(Map<String, dynamic> json) {
    return Staff(
      id: json['id'] as String,
      name: json['name'] as String,
      position: (json['position'] ?? '') as String,
      signature: json['signature'] as String?,
    );
  }
}

class Pic {
  String id;
  String name;
  String position;

  Pic({required this.id, required String name, String position = ''})
    : name = _clean(name),
      position = _clean(position);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'position': position,
  };

  factory Pic.fromJson(Map<String, dynamic> json) {
    return Pic(
      id: json['id'] as String,
      name: json['name'] as String,
      position: (json['position'] ?? '') as String,
    );
  }
}

// ---- Evidence SLA Bulanan ----
const _slaPointTitles = <String>[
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

const _slaDefaultLocation = 'UP3 PINRANG & ULP TERSEBAR';
const _customLocationValue = '__custom_location__';

class SlaPoint {
  final String judul;
  List<String> fotos;
  bool noActivity;

  SlaPoint({
    required this.judul,
    List<String>? fotos,
    this.noActivity = false,
  }) : fotos = List<String>.from(fotos ?? const []);

  Map<String, dynamic> toJson() => {
    'judul': judul,
    'fotos': fotos,
    'noActivity': noActivity,
  };

  factory SlaPoint.fromJson(Map<String, dynamic> json) {
    return SlaPoint(
      judul: (json['judul'] ?? '') as String,
      fotos: (json['fotos'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      noActivity: (json['noActivity'] ?? false) as bool,
    );
  }
}

class SlaEvidence {
  String id;
  DateTime bulan;
  String lokasi;
  List<SlaPoint> points;
  DateTime updatedAt;
  bool isFinalized;

  SlaEvidence({
    required this.id,
    DateTime? bulan,
    String lokasi = _slaDefaultLocation,
    List<SlaPoint>? points,
    DateTime? updatedAt,
    this.isFinalized = false,
  }) : bulan = bulan ?? DateTime(DateTime.now().year, DateTime.now().month),
       lokasi = _clean(lokasi),
       points = points ?? defaultSlaPoints(),
       updatedAt = updatedAt ?? DateTime.now();

  static List<SlaPoint> defaultSlaPoints() =>
      _slaPointTitles.map((t) => SlaPoint(judul: t)).toList();

  String get bulanLabel {
    final formatter = DateFormat('MMMM yyyy', 'id_ID');
    return formatter.format(bulan);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'bulan': bulan.toIso8601String(),
    'lokasi': lokasi,
    'points': points.map((e) => e.toJson()).toList(),
    'updatedAt': updatedAt.toIso8601String(),
    'isFinalized': isFinalized,
  };

  factory SlaEvidence.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'] as List<dynamic>?;
    final points = rawPoints != null
        ? rawPoints
            .map((e) => SlaPoint.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : SlaEvidence.defaultSlaPoints();
    return SlaEvidence(
      id: json['id'] as String,
      bulan: DateTime.tryParse(json['bulan'] as String? ?? '') ??
          DateTime(DateTime.now().year, DateTime.now().month),
      lokasi: (json['lokasi'] ?? _slaDefaultLocation) as String,
      points: points.length == 11 ? points : SlaEvidence.defaultSlaPoints(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      isFinalized: (json['isFinalized'] ?? false) as bool,
    );
  }
}

class Finding {
  String text;
  String? picId;
  DateTime? target;
  Finding({String text = '', this.picId, this.target}) : text = _clean(text);

  Map<String, dynamic> toJson() => {
    'text': text,
    'picId': picId,
    'target': target?.toIso8601String(),
  };
  factory Finding.fromJson(Map<String, dynamic> json) {
    return Finding(
      text: (json['text'] ?? '') as String,
      picId: json['picId'] as String?,
      target: json['target'] == null
          ? null
          : DateTime.tryParse(json['target'] as String),
    );
  }
}

class Inspection {
  String id;
  DateTime date;
  DateTime updatedAt;
  String unitId;
  List<Finding> findings;
  String notes;
  String? picSignerId;
  String? signature;
  String compositeImage;
  List<String> images;
  double? sigX;
  double? sigY;
  double? sigW;
  bool sigAbsolute;
  bool signatureCropped;
  bool sigPosV2;
  int sigLayoutVersion;
  bool showSignature;
  bool isFinalized;

  Inspection({
    required this.id,
    required this.date,
    DateTime? updatedAt,
    required this.unitId,
    required this.findings,
    String notes = '',
    this.picSignerId,
    this.signature,
    this.compositeImage = '',
    this.images = const [],
    this.sigX,
    this.sigY,
    this.sigW,
    this.sigAbsolute = false,
    this.signatureCropped = false,
    this.sigPosV2 = false,
    this.sigLayoutVersion = 0,
    this.showSignature = true,
    this.isFinalized = false,
  }) : updatedAt = updatedAt ?? date,
       notes = _cleanMultiline(notes);

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'unitId': unitId,
    'findings': findings.map((item) => item.toJson()).toList(),
    'notes': notes,
    'picSignerId': picSignerId,
    'signature': signature,
    'compositeImage': compositeImage,
    'images': images,
    'sigX': sigX,
    'sigY': sigY,
    'sigW': sigW,
    'sigAbsolute': sigAbsolute,
    'signatureCropped': signatureCropped,
    'sigPosV2': sigPosV2,
    'sigLayoutVersion': sigLayoutVersion,
    'showSignature': showSignature,
    'isFinalized': isFinalized,
  };

  factory Inspection.fromJson(Map<String, dynamic> json) {
    final rawFindings = (json['findings'] as List<dynamic>? ?? []);
    return Inspection(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.parse(json['date'] as String),
      unitId: json['unitId'] as String,
      findings: rawFindings
          .map((item) => Finding.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      notes: (json['notes'] ?? '') as String,
      picSignerId: json['picSignerId'] as String?,
      signature: json['signature'] as String?,
      compositeImage: (json['compositeImage'] ?? '') as String,
      images: (json['images'] as List<dynamic>? ?? []).cast<String>(),
      sigX: json['sigX'] as double?,
      sigY: json['sigY'] as double?,
      sigW: json['sigW'] as double?,
      sigAbsolute: json['sigAbsolute'] as bool? ?? false,
      signatureCropped: json['signatureCropped'] as bool? ?? false,
      sigPosV2: json['sigPosV2'] as bool? ?? false,
      sigLayoutVersion: json['sigLayoutVersion'] as int? ?? 0,
      showSignature: json['showSignature'] as bool? ?? true,
      isFinalized: json['isFinalized'] as bool? ?? false,
    );
  }
}

class AppStore extends ChangeNotifier {
  final SharedPreferences prefs;
  AppSigner? signer;
  Uint8List? logoBytes;
  List<Unit> units = [];
  List<Location> locations = [];
  List<Staff> staff = [];
  List<Pic> pics = [];
  List<Inspection> inspections = [];
  List<SlaEvidence> slaEvidences = [];
  String companyName = 'PT. TAMESTI PALIKSSA SEJAHTERA';
  ThemeMode themeMode = ThemeMode.system;
  String locale = 'id';
  bool reducedMotion = false;
  final ValueNotifier<int> busy = ValueNotifier<int>(0);
  bool get isBusy => busy.value > 0;

  AppStore(this.prefs);

  /// Menampilkan overlay loading global selama [action] berjalan.
  /// Aman untuk dipanggil bertingkat (counter, bukan bool).
  /// Tidak memanggil notifyListeners agar tidak merebuild seluruh aplikasi;
  /// overlay mendengarkan [busy] lewat ValueListenableBuilder.
  Future<T> runBusy<T>(Future<T> Function() action) async {
    busy.value++;
    try {
      return await action();
    } finally {
      busy.value--;
    }
  }

  Future<void> load() async {
    final unitData = prefs.getString('units');
    final locationData = prefs.getString('locations');
    final staffData = prefs.getString('staff');
    final picData = prefs.getString('pics');
    final inspectionData = prefs.getString('inspections');
    final slaData = prefs.getString('slaEvidences');

    if (unitData != null) {
      final rawUnits = jsonDecode(unitData) as List<dynamic>;
      units = rawUnits
          .map((item) => Unit.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      if (locationData == null) {
        final migratedLocations = <String, Location>{};
        for (final raw in rawUnits) {
          final json = Map<String, dynamic>.from(raw);
          final legacyCode = _clean(json['code'] as String?);
          if (legacyCode.isNotEmpty) {
            final id = _locationId(legacyCode);
            migratedLocations[id] = Location(id: id, name: legacyCode);
          }
        }
        locations = migratedLocations.values.toList();
      }
    }
    if (locationData != null) {
      locations = (jsonDecode(locationData) as List<dynamic>)
          .map((item) => Location.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (staffData != null) {
      staff = (jsonDecode(staffData) as List<dynamic>)
          .map((item) => Staff.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (picData != null) {
      pics = (jsonDecode(picData) as List<dynamic>)
          .map((item) => Pic.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (inspectionData != null) {
      inspections = (jsonDecode(inspectionData) as List<dynamic>)
          .map((item) => Inspection.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (slaData != null) {
      slaEvidences = (jsonDecode(slaData) as List<dynamic>)
          .map((item) => SlaEvidence.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    companyName = prefs.getString('companyName') ?? companyName;
    themeMode = switch (prefs.getString('themeMode')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    reducedMotion = prefs.getBool('reducedMotion') ?? false;
    locale = prefs.getString('locale') ?? 'id';
    AppLocale.current = locale;
  }

  Future<void> setLocale(String value) async {
    locale = value == 'en' ? 'en' : 'id';
    AppLocale.current = locale;
    await prefs.setString('locale', locale);
    notifyListeners();
  }

  Future<void> setReducedMotion(bool value) async {
    reducedMotion = value;
    await prefs.setBool('reducedMotion', value);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await prefs.setString('themeMode', switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    notifyListeners();
  }

  Unit? findUnit(String id) {
    for (final item in units) {
      if (item.id == id) return item;
    }
    return null;
  }

  Location? findLocation(String? id) {
    if (id == null) return null;
    for (final item in locations) {
      if (item.id == id) return item;
    }
    return null;
  }

  String locationNameFor(Unit unit) =>
      findLocation(unit.locationId)?.name ?? unit.locationId;

  Staff? findStaff(String? id) {
    if (id == null) return null;
    for (final item in staff) {
      if (item.id == id) return item;
    }
    return null;
  }

  Pic? findPic(String? id) {
    if (id == null) return null;
    for (final item in pics) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> saveAll() => runBusy(() async {
    await prefs.setString(
      'units',
      jsonEncode(units.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'locations',
      jsonEncode(locations.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'staff',
      jsonEncode(staff.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'pics',
      jsonEncode(pics.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'inspections',
      jsonEncode(inspections.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'slaEvidences',
      jsonEncode(slaEvidences.map((e) => e.toJson()).toList()),
    );
    await prefs.setString('companyName', companyName);
    notifyListeners();
  });

  Future<void> saveLocation(Location value) async {
    locations.removeWhere((item) => item.id == value.id);
    locations.add(value);
    await saveAll();
  }

  Future<void> saveUnit(Unit value) async {
    units.removeWhere((item) => item.id == value.id);
    units.add(value);
    await saveAll();
  }

  Future<void> deleteUnit(String id) async {
    units.removeWhere((item) => item.id == id);
    await saveAll();
  }

  Future<void> saveStaff(Staff value) async {
    staff.removeWhere((item) => item.id == value.id);
    staff.add(value);
    await saveAll();
  }

  Future<void> deleteStaff(String id) async {
    staff.removeWhere((item) => item.id == id);
    await saveAll();
  }

  Future<void> savePic(Pic value) async {
    pics.removeWhere((item) => item.id == value.id);
    pics.add(value);
    await saveAll();
  }

  Future<void> deletePic(String id) async {
    pics.removeWhere((item) => item.id == id);
    await saveAll();
  }

  Future<void> saveInspection(Inspection value) async {
    value.updatedAt = DateTime.now();
    // Migrate base64 images to file storage (hash-based filenames)
    final migratedImages = <String>[];
    for (final img in value.images) {
      if (img.startsWith('data:image') || img.length > 200) {
        // Base64 data - save to file
        final hash = await ImageStorage.saveImage(img);
        if (hash.isNotEmpty) migratedImages.add(hash);
      } else {
        // Already a filename/hash
        migratedImages.add(img);
      }
    }
    value.images = migratedImages;
    inspections.removeWhere((item) => item.id == value.id);
    inspections.insert(0, value);
    await saveAll();
  }

  Future<void> deleteInspection(String id) async {
    inspections.removeWhere((item) => item.id == id);
    await saveAll();
  }

  Future<void> saveCompany(String value) async {
    if (value.trim().isNotEmpty) companyName = value.trim();
    await saveAll();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkForUpdate(context);
    });
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _createNew(BuildContext context) async {
    final value = await showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(80, 180, 1000, 1000),
      items: [
        PopupMenuItem(value: 'New Inspection', child: Text(tr('Inspeksi baru'))),
        PopupMenuItem(
            value: 'New SLA', child: Text(tr('Evidence SLA baru'))),
      ],
    );
    if (value != null && context.mounted) _navigateMacMenu(context, value);
  }

  List<_RecentItem> _recentWork(BuildContext context) {
    final store = StoreScope.of(context);
    final items = <_RecentItem>[];
    for (final item in store.inspections) {
      final unit = store.findUnit(item.unitId);
      items.add(
        _RecentItem(
          icon: Icons.fact_check_outlined,
          title: unit?.name ?? item.unitId,
          subtitle: item.isFinalized ? 'Selesai' : 'Draft',
          updatedAt: item.updatedAt,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => InspectionFormPage(data: item)),
          ),
        ),
      );
    }
    for (final item in store.slaEvidences) {
      items.add(
        _RecentItem(
          icon: Icons.photo_library_outlined,
          title: 'Evidence SLA ${item.lokasi} ${item.bulanLabel}',
          subtitle: item.isFinalized ? 'Selesai' : 'Draft',
          updatedAt: item.updatedAt,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => SlaEvidenceFormPage(data: item)),
          ),
        ),
      );
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final recent = _recentWork(context);

    return Scaffold(
      body: MacShell(
        selected: 'Beranda',
        onSelected: (value) => _navigateMacMenu(context, value),
        title: tr('Beranda'),
        subtitle: tr('DynaiSpace · Everything works better together.'),
        child: _HomeWorkspace(
          greeting: _greeting(),
          recent: recent,
          onCreate: () => _createNew(context),
          onOpenInspection: () =>
              _navigateMacMenu(context, 'Inspeksi Bulanan'),
          onOpenSla: () =>
              _navigateMacMenu(context, 'Evidence SLA Bulanan'),
        ),
      ),
    );
  }
}

class _RecentItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final DateTime updatedAt;
  final VoidCallback onTap;

  const _RecentItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.updatedAt,
    required this.onTap,
  });
}

class _HomeWorkspace extends StatelessWidget {
  final String greeting;
  final List<_RecentItem> recent;
  final VoidCallback onCreate;
  final VoidCallback onOpenInspection;
  final VoidCallback onOpenSla;

  const _HomeWorkspace({
    required this.greeting,
    required this.recent,
    required this.onCreate,
    required this.onOpenInspection,
    required this.onOpenSla,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MacThemeScope.of(context).reducedMotion ||
        MediaQuery.disableAnimationsOf(context);
    final animate = !reduced;
    return Stack(
      children: [
        if (!reduced) const Positioned.fill(child: _AmbientGlow()),
        SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _FadeSlideIn(
                      index: 0,
                      animate: animate,
                      child: Image.asset(
                        'assets/images/dynaispace-logo-mark.png',
                        width: 72,
                        height: 72,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.auto_awesome,
                          size: 60,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _FadeSlideIn(
                      index: 1,
                      animate: animate,
                      child: Text(
                        greeting,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _FadeSlideIn(
                      index: 2,
                      animate: animate,
                      child: Text(tr('Your space. Your momentum.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _FadeSlideIn(
                      index: 3,
                      animate: animate,
                      child: Text(tr('A connected space for your projects, work, documents, and ideas.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    _FadeSlideIn(
                      index: 4,
                      animate: animate,
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: onCreate,
                            icon: const Icon(Icons.add, size: 17),
                            label: Text(tr('Create new')),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => ScaffoldMessenger.of(context)
                                .showSnackBar(
                              SnackBar(
                                content: Text(tr('Dynai AI akan segera hadir.')),
                                duration: const Duration(seconds: 4),
                              ),
                            ),
                            icon: const Icon(Icons.auto_awesome_outlined,
                                size: 17),
                            label: Text(tr('Ask Dynai AI · coming soon')),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 44),
                    _FadeSlideIn(
                      index: 5,
                      animate: animate,
                      child: Row(
                        children: [
                          Icon(Icons.history,
                              size: 16, color: colors.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Text(tr('Recent work'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (recent.isEmpty)
                      _FadeSlideIn(
                        index: 6,
                        animate: animate,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius:
                                BorderRadius.circular(MacMetrics.cardRadius),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Text(tr('Belum ada aktivitas. Mulai dengan membuat laporan atau evidence baru.'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13, color: colors.onSurfaceVariant),
                          ),
                        ),
                      )
                    else
                      ...List<_RecentItem>.from(recent).asMap().entries.map(
                            (entry) => _FadeSlideIn(
                              index: 6 + entry.key,
                              animate: animate,
                              child: _RecentTile(item: entry.value),
                            ),
                          ),
                    const SizedBox(height: 32),
                    _FadeSlideIn(
                      index: 12,
                      animate: animate,
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: onOpenInspection,
                              icon: const Icon(Icons.fact_check_outlined),
                              label: Text(tr('Work Reports')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: onOpenSla,
                              icon: const Icon(Icons.photo_library_outlined),
                              label: Text(tr('SLA Evidence')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentTile extends StatelessWidget {
  final _RecentItem item;
  const _RecentTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: colors.primary.withValues(alpha: 0.12),
            child: Icon(item.icon, size: 18, color: colors.primary),
          ),
          title: Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${item.subtitle} · ${DateFormat('dd MMM yyyy', 'id_ID').format(item.updatedAt)}',
            style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
          ),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: item.onTap,
        ),
      ),
    );
  }
}

class _FadeSlideIn extends StatefulWidget {
  final int index;
  final bool animate;
  final Widget child;
  const _FadeSlideIn({
    required this.index,
    required this.animate,
    required this.child,
  });

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    final reduced = !widget.animate;
    _controller = AnimationController(
      vsync: this,
      duration: reduced
          ? Duration.zero
          : Duration(milliseconds: 420 + widget.index * 45),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    if (reduced) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(_animation),
        child: widget.child,
      ),
    );
  }
}

class _AmbientGlow extends StatefulWidget {
  const _AmbientGlow();

  @override
  State<_AmbientGlow> createState() => _AmbientGlowState();
}

class _AmbientGlowState extends State<_AmbientGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _GlowPainter(
            color: colors.primary.withValues(alpha: 0.06 + _controller.value * 0.05),
            violet: MacColors.accentViolet
                .withValues(alpha: 0.04 + (1 - _controller.value) * 0.04),
          ),
        ),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final Color color;
  final Color violet;

  const _GlowPainter({required this.color, required this.violet});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.6),
          radius: 1.2,
          colors: [color, Colors.transparent],
        ).createShader(Offset.zero & size),
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.6, 0.5),
          radius: 1.0,
          colors: [violet, Colors.transparent],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.violet != violet;
}

class MasterPage extends StatelessWidget {
  const MasterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MacShell(
        selected: 'Pengaturan Master',
        onSelected: (value) => _navigateMacMenu(context, value),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 8),
            MacSection(
              title: tr('Master Data'),
              child: Column(
                children: [
                  MasterTile('Master Unit', Icons.business, () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UnitPage()),
                    );
                  }),
                  const Divider(),
                  Builder(
                    builder: (context) {
                      return MasterTile(
                        'Master PIC',
                        Icons.assignment_ind_outlined,
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const PicPage()),
                          );
                        },
                      );
                    },
                  ),
                  const Divider(),
                  Builder(
                    builder: (context) {
                      return MasterTile(
                        'Master Penanda Tangan',
                        Icons.draw_outlined,
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const StaffPage(),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const Divider(),
                  Builder(
                    builder: (context) {
                      final store = StoreScope.of(context);
                      return MasterTile(
                        'Master Lokasi',
                        Icons.map_outlined,
                        () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LocationPage(),
                            ),
                          );
                        },
                        subtitle: store.locations.isEmpty
                            ? 'Pilih lokasi untuk unit'
                            : '${store.locations.length} lokasi',
                      );
                    },
                  ),
                  const Divider(),
                  MasterTile('Pengaturan Umum', Icons.tune, () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MasterTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final VoidCallback onTap;
  const MasterTile(
    this.title,
    this.icon,
    this.onTap, {
    this.subtitle,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 18),
      title: Text(title, style: const TextStyle(fontSize: 13)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
      trailing: const Icon(Icons.chevron_right, size: 14),
      onTap: onTap,
    );
  }
}

class LocationPage extends StatelessWidget {
  const LocationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final locations = [...store.locations]
      ..sort((a, b) => a.name.compareTo(b.name));
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Master Lokasi'),
      actions: [
        FilledButton.icon(
          onPressed: () => editLocation(context),
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah Lokasi')),
        ),
        const SizedBox(width: 8),
      ],
      body: locations.isEmpty
          ? const EmptyState(
              'Belum ada lokasi. Isi Data Master dari Master Unit.',
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              itemCount: locations.length,
              itemBuilder: (context, index) {
                final location = locations[index];
                final count = store.units
                    .where((unit) => unit.locationId == location.id)
                    .length;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(location.name),
                    subtitle: Text('$count unit'),
                    trailing: IconButton(
                      tooltip: tr('Edit'),
                      onPressed: () => editLocation(context, value: location),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> editLocation(BuildContext context, {Location? value}) async {
  final result = await showDialog<Location>(
    context: context,
    builder: (_) => _LocationDialog(value: value),
  );
  if (result != null && context.mounted) {
    await StoreScope.of(context).saveLocation(result);
  }
}

class _LocationDialog extends StatefulWidget {
  final Location? value;

  const _LocationDialog({this.value});

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value?.name ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.value == null ? 'Tambah Lokasi' : 'Edit Lokasi'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: tr('Nama lokasi')),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (_controller.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Location(
                id: widget.value?.id ?? _locationId(_controller.text),
                name: _controller.text,
              ),
            );
          },
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}

Future<void> seedUnits(BuildContext context) async {
  final store = StoreScope.of(context);
  final added = <String>{};
  final baseLocations = <String>{};
  var changed = false;
  final stamp = DateTime.now().microsecondsSinceEpoch.toString();
  for (final row in _seedUnitData) {
    if (row.length < 2) continue;
    final name = row[0];
    final locationName = row[1];
    baseLocations.add(locationName);
    final locationId = _locationId(locationName);
    if (!store.locations.any((item) => item.id == locationId)) {
      store.locations.add(Location(id: locationId, name: locationName));
      changed = true;
    }
    if (!store.units.any((u) => u.name == name && u.locationId == locationId)) {
      store.units.add(
        Unit(
          id: 'seed_${stamp}_${added.length}',
          name: name,
          locationId: locationId,
        ),
      );
      added.add(name);
      changed = true;
    }
  }

  // Lokasi gabungan dipakai dropdown Lokasi Umum SLA.
  for (final base in baseLocations) {
    final combined = '$base & ULP TERSEBAR';
    final id = _locationId(combined);
    if (!store.locations.any((item) => item.id == id)) {
      store.locations.add(Location(id: id, name: combined));
      changed = true;
    }
  }

  if (changed) {
    await store.saveAll();
  }
  if (context.mounted) {
    showAppSnack(
      context,
      added.isEmpty
          ? (changed ? 'Lokasi baru disisipkan.' : 'Semua unit master sudah ada.')
          : '${added.length} unit baru disisipkan.',
    );
  }
}

class UnitPage extends StatelessWidget {
  const UnitPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final locations = [...store.locations]
      ..sort((a, b) => a.name.compareTo(b.name));
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Master Unit'),
      subtitle: tr('Kelola unit berdasarkan lokasi'),
      actions: [
        OutlinedButton.icon(
          onPressed: () => seedUnits(context),
          icon: const Icon(Icons.download_done_outlined, size: 16),
          label: Text(tr('Isi Data Master')),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: () => editUnit(context),
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah Unit')),
        ),
        const SizedBox(width: 8),
      ],
      body: locations.isEmpty
          ? const EmptyState('Belum ada lokasi. Klik Isi Data Master.')
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              itemCount: locations.length,
              itemBuilder: (context, index) {
                final location = locations[index];
                final units = store.units
                    .where((u) => u.locationId == location.id)
                    .toList();
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primaryContainer,
                      child: Icon(
                        Icons.location_on_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      location.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${units.length} unit',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    children: units.isEmpty
                        ? [
                            ListTile(
                              title: Text(tr('Belum ada unit di lokasi ini')),
                            ),
                          ]
                        : units
                              .map(
                                (unit) => ListTile(
                                  contentPadding: const EdgeInsets.only(
                                    left: 72,
                                    right: 16,
                                  ),
                                  title: Text(
                                    unit.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Wrap(
                                    spacing: 2,
                                    children: [
                                      IconButton(
                                        tooltip: tr('Edit'),
                                        onPressed: () =>
                                            editUnit(context, value: unit),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 19,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: tr('Hapus'),
                                        onPressed: () => deleteConfirm(
                                          context,
                                          'unit ini',
                                          () => store.deleteUnit(unit.id),
                                        ),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: MacColors.danger,
                                          size: 19,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> selectUnit(
  BuildContext context,
  AppStore store,
  String? selectedId,
  ValueChanged<String> onSelected,
) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _UnitPickerDialog(store: store, selectedId: selectedId),
  );
  if (result != null) onSelected(result);
}

class _UnitPickerDialog extends StatefulWidget {
  final AppStore store;
  final String? selectedId;

  const _UnitPickerDialog({required this.store, this.selectedId});

  @override
  State<_UnitPickerDialog> createState() => _UnitPickerDialogState();
}

class _UnitPickerDialogState extends State<_UnitPickerDialog> {
  late final TextEditingController _controller;
  late List<Unit> _filtered;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _filtered = List<Unit>.from(widget.store.units);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _filter(String value) {
    final query = value.trim().toLowerCase();
    setState(() {
      _filtered = widget.store.units.where((unit) {
        final location = widget.store.locationNameFor(unit).toLowerCase();
        return unit.name.toLowerCase().contains(query) ||
            location.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Pilih Unit / Lokasi')),
      content: SizedBox(
        width: 520,
        height: 480,
        child: Column(
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _filter,
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: tr('Cari unit atau lokasi...'),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _filtered.isEmpty
                  ? Center(child: Text(tr('Unit tidak ditemukan.')))
                  : ListView.separated(
                      itemCount: _filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final unit = _filtered[index];
                        return ListTile(
                          selected: unit.id == widget.selectedId,
                          leading: const Icon(
                            Icons.business_outlined,
                            size: 19,
                          ),
                          title: Text(
                            unit.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            widget.store.locationNameFor(unit),
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, unit.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Batal')),
        ),
      ],
    );
  }
}

Future<void> editUnit(BuildContext context, {Unit? value}) async {
  final name = TextEditingController(text: value?.name ?? '');
  final store = StoreScope.of(context);

  final result = await showDialog<Unit>(
    context: context,
    builder: (ctx) =>
        _UnitDialog(name: name, value: value, locations: store.locations),
  );

  if (result != null && context.mounted) {
    await StoreScope.of(context).saveUnit(result);
  }
}

class _UnitDialog extends StatefulWidget {
  final TextEditingController name;
  final Unit? value;
  final List<Location> locations;

  const _UnitDialog({required this.name, this.value, required this.locations});

  @override
  State<_UnitDialog> createState() => _UnitDialogState();
}

class _UnitDialogState extends State<_UnitDialog> {
  String? locationId;

  @override
  void initState() {
    super.initState();
    locationId = widget.value?.locationId;
  }

  @override
  void dispose() {
    widget.name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.value == null ? 'Tambah Unit' : 'Edit Unit'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.name,
              autofocus: true,
              decoration: InputDecoration(labelText: tr('Nama unit')),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue:
                  widget.locations.any((item) => item.id == locationId)
                  ? locationId
                  : null,
              decoration: InputDecoration(labelText: tr('Lokasi')),
              items: widget.locations
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => locationId = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (widget.name.text.trim().isEmpty || locationId == null) return;
            Navigator.pop(
              context,
              Unit(
                id:
                    widget.value?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                name: widget.name.text.trim(),
                locationId: locationId!,
              ),
            );
          },
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}

class PicPage extends StatelessWidget {
  const PicPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Master PIC'),
      subtitle: tr('PIC penanggung jawab temuan inspeksi'),
      actions: [
        FilledButton.icon(
          onPressed: () => editPic(context),
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah PIC')),
        ),
        const SizedBox(width: 8),
      ],
      body: store.pics.isEmpty
          ? const EmptyState('Belum ada PIC. Tambahkan PIC untuk kolom temuan.')
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              itemCount: store.pics.length,
              itemBuilder: (context, index) {
                final person = store.pics[index];
                final theme = Theme.of(context);
                final palette = _cardPalette(context);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: palette.bg,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
                    side: BorderSide(color: palette.outline),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        person.name.isNotEmpty
                            ? person.name[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      person.name,
                      style: TextStyle(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      person.position.isEmpty
                          ? 'Jabatan belum diisi'
                          : person.position,
                      style: TextStyle(
                        color: palette.onVariant,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => editPic(context, value: person),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: tr('Edit PIC'),
                        ),
                        IconButton(
                          onPressed: () => deleteConfirm(
                            context,
                            'PIC ini',
                            () => store.deletePic(person.id),
                          ),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: MacColors.danger,
                            size: 20,
                          ),
                          tooltip: tr('Hapus PIC'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> editPic(BuildContext context, {Pic? value}) async {
  final name = TextEditingController(text: value?.name ?? '');
  final position = TextEditingController(text: value?.position ?? '');
  final result = await showDialog<Pic>(
    context: context,
    builder: (_) => _PicDialog(name: name, position: position, value: value),
  );
  if (result != null && context.mounted) {
    await StoreScope.of(context).savePic(result);
  }
}

class _PicDialog extends StatefulWidget {
  final TextEditingController name;
  final TextEditingController position;
  final Pic? value;

  const _PicDialog({required this.name, required this.position, this.value});

  @override
  State<_PicDialog> createState() => _PicDialogState();
}

class _PicDialogState extends State<_PicDialog> {
  @override
  void dispose() {
    widget.name.dispose();
    widget.position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.value == null ? 'Tambah PIC' : 'Edit PIC'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.name,
              autofocus: true,
              decoration: InputDecoration(labelText: tr('Nama PIC')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.position,
              decoration: InputDecoration(labelText: tr('Jabatan / Divisi')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (widget.name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Pic(
                id:
                    widget.value?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                name: widget.name.text.trim(),
                position: widget.position.text.trim(),
              ),
            );
          },
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}

class StaffPage extends StatelessWidget {
  const StaffPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Master Penanda Tangan'),
      subtitle: tr('Penanda tangan laporan dan TTD digital'),
      actions: [
        FilledButton.icon(
          onPressed: () => editStaff(context),
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah')),
        ),
        const SizedBox(width: 8),
      ],
      body: store.staff.isEmpty
          ? const EmptyState(
              'Belum ada penanda tangan. Tambahkan penanda tangan dan TTD digital.',
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              itemCount: store.staff.length,
              itemBuilder: (context, index) {
                final person = store.staff[index];
                final theme = Theme.of(context);
                final palette = _cardPalette(context);
                final hasSig = person.signature != null;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: palette.bg,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
                    side: BorderSide(color: palette.outline),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        person.name.isNotEmpty
                            ? person.name[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    title: Text(
                      person.name,
                      style: TextStyle(
                        color: palette.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      person.position.isEmpty
                          ? 'Jabatan belum diisi'
                          : person.position,
                      style: TextStyle(
                        color: palette.onVariant,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: hasSig
                                ? const Color(0xFFE6F4EA)
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            hasSig ? 'TTD Tersedia' : 'TTD belum ada',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: hasSig ? MacColors.statusSuccess : palette.onVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => showStaffQr(context, person, store),
                          icon: const Icon(
                            Icons.qr_code_outlined,
                            color: MacColors.accent,
                            size: 20,
                          ),
                          tooltip: tr('Tampilkan QR Verifikasi'),
                        ),
                        IconButton(
                          tooltip: tr('Edit'),
                          onPressed: () => editStaff(context, value: person),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: tr('Hapus'),
                          onPressed: () => deleteConfirm(
                            context,
                            'staff ini',
                            () => store.deleteStaff(person.id),
                          ),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: MacColors.danger,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> showVerificationDialog(BuildContext context) async {
  final controller = TextEditingController();
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Verifikasi TTD Digital')),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Tempel teks dari hasil scan QR TTD untuk memverifikasi keaslian dokumen.'),
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 8,
              decoration: InputDecoration(
                hintText: tr('Paste data QR di sini...'),
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('Tutup')),
        ),
        FilledButton(
          onPressed: () {
            final text = controller.text.trim();
            if (text.isEmpty) return;

            final lines = text.split('\n');
            final data = <String, String>{};
            for (final line in lines) {
              final parts = line.split(': ');
              if (parts.length == 2) {
                data[parts[0].trim()] = parts[1].trim();
              }
            }

            final store = StoreScope.of(context);
            final certFingerprint = data['SERT'];
            final appFingerprint = store.signer?.fingerprint;
            final isValid =
                appFingerprint != null && certFingerprint == appFingerprint;

            showDialog(
              context: context,
              builder: (ctx2) => AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      isValid ? Icons.check_circle : Icons.error,
                      color: isValid ? MacColors.statusSuccess : MacColors.statusError,
                    ),
                    const SizedBox(width: 8),
                    Text(isValid ? 'TTD Valid' : 'TTD Tidak Valid'),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isValid)
                      Text(tr('Dokumen ini ditandatangani secara digital oleh aplikasi resmi.'),
                      )
                    else
                      Text(tr('Peringatan: Sertifikat penanda tangan tidak dikenali atau dokumen mungkin palsu.'),
                      ),
                    const Divider(height: 24),
                    Text('${tr('Nama')}: ${data['Nama'] ?? '-'}'),
                    Text('${tr('Jabatan')}: ${data['Jabatan'] ?? '-'}'),
                    Text('${tr('Unit')}: ${data['Unit'] ?? '-'}'),
                    Text('${tr('Tanggal')}: ${data['Tanggal'] ?? '-'}'),
                    const SizedBox(height: 8),
                    Text(
                      'Hash TTD: ${data['SHA256'] ?? '-'}',
                      style: const TextStyle(fontSize: 10, color: MacColors.secondaryDark),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx2),
                    child: Text(tr('OK')),
                  ),
                ],
              ),
            );
          },
          child: Text(tr('Verifikasi')),
        ),
      ],
    ),
  );
  controller.dispose();
}

Future<void> showStaffQr(
  BuildContext context,
  Staff staff,
  AppStore store,
) async {
  final dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());

  String qrPayload = 'TAMESTI DIGITAL VERIFY v1\n';
  qrPayload += 'Nama: ${staff.name}\n';
  qrPayload += 'Jabatan: ${staff.position}\n';
  qrPayload += 'Unit: (Sesuai Laporan)\n';
  qrPayload += 'Tanggal: $dateStr\n';

  if (staff.signature != null) {
    try {
      final sigBytes = base64Decode(staff.signature!);
      final hash = sha256.convert(sigBytes).toString().toUpperCase();
      final formattedHash = hash
          .replaceAllMapped(RegExp(r'.{4}'), (match) => '${match.group(0)} ')
          .trim();
      qrPayload += 'SHA256: $formattedHash\n';
      if (store.signer != null) {
        qrPayload += 'SERT: ${store.signer!.fingerprint}';
      }
    } catch (_) {}
  }

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('QR Verifikasi: ${staff.name}'),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 200,
              height: 200,
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: QrImageView(
                data: qrPayload,
                version: QrVersions.auto,
                size: 200.0,
              ),
            ),
            const SizedBox(height: 16),
            Text(tr('Scan QR ini untuk memverifikasi identitas penanda tangan.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: qrPayload));
            showAppSnack(context, tr('Teks verifikasi disalin'));
          },
          child: Text(tr('Salin Teks')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('Tutup')),
        ),
      ],
    ),
  );
}

Future<void> editStaff(BuildContext context, {Staff? value}) async {
  final name = TextEditingController(text: value?.name ?? '');
  final position = TextEditingController(text: value?.position ?? '');
  final result = await showDialog<Staff>(
    context: context,
    builder: (ctx) =>
        _StaffDialog(name: name, position: position, value: value),
  );

  if (result != null && context.mounted) {
    await StoreScope.of(context).saveStaff(result);
  }
}

class _StaffDialog extends StatefulWidget {
  final TextEditingController name;
  final TextEditingController position;
  final Staff? value;

  const _StaffDialog({required this.name, required this.position, this.value});

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  String? signature;

  @override
  void initState() {
    super.initState();
    signature = widget.value?.signature;
  }

  @override
  void dispose() {
    widget.name.dispose();
    widget.position.dispose();
    super.dispose();
  }

  Future<void> pickSignature() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      final bytes = await XFile(result.files.single.path!).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final resized = img.copyResize(decoded, width: 600);
        setState(() {
          signature = base64Encode(img.encodePng(resized));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.value == null ? 'Tambah PIC' : 'Edit PIC'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.name,
              autofocus: true,
              decoration: InputDecoration(labelText: tr('Nama PIC')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.position,
              decoration: InputDecoration(labelText: tr('Jabatan')),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(tr('Tanda Tangan:'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (signature != null)
                  Container(
                    width: 100,
                    height: 50,
                    decoration: BoxDecoration(
                      border: Border.all(color: MacColors.separatorDark),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: safeImageMemory(
                      base64Decode(signature!),
                      fit: BoxFit.contain,
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: pickSignature,
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: Text(tr('Upload')),
                ),
                if (signature != null)
                  IconButton(
                    onPressed: () => setState(() => signature = null),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: MacColors.statusError,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () {
            if (widget.name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Staff(
                id:
                    widget.value?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                name: widget.name.text.trim(),
                position: widget.position.text.trim(),
                signature: signature,
              ),
            );
          },
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController company;

  @override
  void initState() {
    super.initState();
    company = TextEditingController(text: StoreScope.of(context).companyName);
  }

  @override
  void dispose() {
    company.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Pengaturan Umum'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Nama perusahaan'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(controller: company),
              const SizedBox(height: 24),
              Text(
                tr('Bahasa aplikasi'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: store.locale,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  helperText: tr('Pilih bahasa yang digunakan antarmuka aplikasi.'),
                ),
                items: [
                  DropdownMenuItem(
                      value: 'id', child: Text(tr('Bahasa Indonesia'))),
                  DropdownMenuItem(value: 'en', child: Text(tr('English'))),
                ],
                onChanged: (value) {
                  if (value != null) store.setLocale(value);
                },
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () async {
                  await store.saveCompany(company.text);
                  if (context.mounted) {
                    showAppSnack(context, tr('Pengaturan tersimpan'));
                  }
                },
                icon: const Icon(Icons.save),
                label: Text(tr('Simpan')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InspectionListPage extends StatefulWidget {
  const InspectionListPage({super.key});
  @override
  State<InspectionListPage> createState() => _InspectionListPageState();
}

class _InspectionListPageState extends State<InspectionListPage> {
  static const pageSize = 10;
  String query = '';
  String selectedPeriod = 'all';
  int page = 0;

  String periodKey(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}';

  String periodLabel(String key) {
    if (key == 'all') return 'Semua periode';
    final parts = key.split('-');
    return DateFormat(
      'MMMM yyyy',
      'id_ID',
    ).format(DateTime(int.parse(parts[0]), int.parse(parts[1])));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final lower = query.trim().toLowerCase();
    final periods =
        store.inspections.map((item) => periodKey(item.date)).toSet().toList()
          ..sort((a, b) => b.compareTo(a));
    if (selectedPeriod != 'all' && !periods.contains(selectedPeriod)) {
      selectedPeriod = 'all';
      page = 0;
    }
    final filtered =
        store.inspections.where((item) {
          final unit = store.findUnit(item.unitId);
          final unitName = unit?.name.toLowerCase() ?? '';
          final location = unit == null
              ? ''
              : store.locationNameFor(unit).toLowerCase();
          final matchesQuery =
              lower.isEmpty ||
              unitName.contains(lower) ||
              location.contains(lower) ||
              dates.format(item.date).toLowerCase().contains(lower);
          final matchesPeriod =
              selectedPeriod == 'all' || periodKey(item.date) == selectedPeriod;
          return matchesQuery && matchesPeriod;
        }).toList()..sort((a, b) {
          if (a.isFinalized != b.isFinalized) {
            return a.isFinalized ? 1 : -1;
          }
          return b.updatedAt.compareTo(a.updatedAt);
        });
    final totalPages = (filtered.length / pageSize).ceil();
    if (totalPages == 0) page = 0;
    if (totalPages > 0 && page >= totalPages) page = totalPages - 1;
    final list = filtered.skip(page * pageSize).take(pageSize).toList();

    void addInspection() {
      if (store.units.isEmpty) {
        showInfo(context, tr('Tambah unit terlebih dahulu di Pengaturan Master.'));
        return;
      }
      final inspection = Inspection(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: DateTime.now(),
        unitId: store.units.first.id,
        findings: [Finding()],
        isFinalized: false,
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InspectionFormPage(data: inspection)),
      );
    }

    return MacScaffold(
      selected: 'Inspeksi Bulanan',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Inspeksi Bulanan'),
      actions: [
        FilledButton.icon(
          onPressed: addInspection,
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah')),
        ),
        const SizedBox(width: 8),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 760;
                final searchField = TextField(
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search, size: 17),
                    hintText: tr('Cari unit/lokasi/tanggal...'),
                  ),
                  onChanged: (value) => setState(() {
                    query = value;
                    page = 0;
                  }),
                );
                final periodField = DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedPeriod,
                  decoration: InputDecoration(
                    labelText: tr('Periode'),
                    prefixIcon: Icon(Icons.calendar_month_outlined, size: 17),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(tr('Semua periode')),
                    ),
                    ...periods.map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(
                          periodLabel(value),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    selectedPeriod = value ?? 'all';
                    page = 0;
                  }),
                );
                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      periodField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    SizedBox(width: 210, child: periodField),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState('Belum ada data inspeksi.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final item = list[index];
                      final unit = store.findUnit(item.unitId);
                      final unitName = unit?.name ?? 'Unit dihapus';
                      final locationName = unit == null
                          ? '-'
                          : store.locationNameFor(unit);
                      final theme = Theme.of(context);
                      final palette = _cardPalette(context);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: palette.bg,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            MacMetrics.cardRadius,
                          ),
                          side: BorderSide(color: palette.outline),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          title: Text(
                            unitName,
                            style: TextStyle(
                              color: palette.onSurface,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '$locationName • ${dates.format(item.date)} • ${item.findings.length} temuan',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          trailing: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 2,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: item.isFinalized
                                      ? MacColors.statusSuccess.withValues(alpha: 0.12)
                                      : MacColors.statusWarning.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  item.isFinalized ? 'SELESAI' : 'DRAFT',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: item.isFinalized
                                        ? MacColors.statusSuccessLight
                                        : MacColors.statusWarningLight,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: tr('Lihat PDF'),
                                onPressed: () => openPdf(context, item),
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  color: MacColors.danger,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                tooltip: tr('Edit'),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        InspectionFormPage(data: item),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 20),
                              ),
                              IconButton(
                                tooltip: tr('Hapus'),
                                onPressed: () => deleteConfirm(
                                  context,
                                  'inspeksi ini',
                                  () => store.deleteInspection(item.id),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: MacColors.danger,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (totalPages > 1)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: page > 0 ? () => setState(() => page--) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'Halaman ${page + 1} dari $totalPages',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    onPressed: page < totalPages - 1
                        ? () => setState(() => page++)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class InspectionFormPage extends StatefulWidget {
  final Inspection data;
  const InspectionFormPage({super.key, required this.data});
  @override
  State<InspectionFormPage> createState() => _InspectionFormPageState();
}

class _InspectionFormPageState extends State<InspectionFormPage> {
  late Inspection data;
  late TextEditingController notes;
  late String _savedSnapshot;
  String? selectedSignerId;

  String _snapshot() {
    final snapshot = data.toJson();
    snapshot['notes'] = notes.text;
    snapshot['picSignerId'] = selectedSignerId;
    return jsonEncode(snapshot);
  }

  bool get _hasUnsavedChanges => _snapshot() != _savedSnapshot;

  Future<void> _handleNavigation(String value) async {
    if (_hasUnsavedChanges && !await _confirmDiscardChanges(context)) return;
    if (context.mounted) _navigateMacMenu(context, value);
  }

  @override
  void initState() {
    super.initState();
    data = Inspection.fromJson(widget.data.toJson());
    notes = TextEditingController(text: data.notes);
    selectedSignerId = data.picSignerId;
    _savedSnapshot = _snapshot();
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final result = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: data.date,
    );
    if (result != null) setState(() => data.date = result);
  }

  Future<bool> saveFormData() async {
    if (data.unitId.isEmpty) {
      showInfo(context, tr('Pilih unit terlebih dahulu.'));
      return false;
    }
    // Data sudah di-clone, hanya update field jika berubah
    if (data.notes != notes.text) data.notes = notes.text;
    if (data.picSignerId != selectedSignerId) {
      data.picSignerId = selectedSignerId;
    }
    data.isFinalized = false;
    final store = StoreScope.of(context);
    await store.saveInspection(data);
    _savedSnapshot = _snapshot();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscardChanges(context);
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: MacScaffold(
        selected: 'Inspeksi Bulanan',
        onSelected: _handleNavigation,
        title: tr('Inspeksi Bulanan'),
        subtitle: tr('Halaman 1 · Data & Temuan'),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 950),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Informasi Utama'),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: chooseDate,
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: tr('Hari / Tanggal Inspeksi'),
                              prefixIcon: Icon(Icons.calendar_today, size: 16),
                            ),
                            child: Text(
                              dates.format(data.date),
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: InkWell(
                          onTap: () => selectUnit(
                            context,
                            store,
                            data.unitId,
                            (id) => setState(() => data.unitId = id),
                          ),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: tr('Unit / Lokasi Inspeksi'),
                              prefixIcon: Icon(Icons.business, size: 16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    data.unitId.isEmpty
                                        ? 'Pilih Unit / Lokasi'
                                        : (() {
                                            final u = store.findUnit(
                                              data.unitId,
                                            );
                                            if (u == null) {
                                              return 'Unit tidak ditemukan';
                                            }
                                            return '${u.name} — ${store.locationNameFor(u)}';
                                          })(),
                                    style: const TextStyle(fontSize: 14),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SectionTitle('Temuan & Masalah (Maks. 5)'),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: OutlinedButton.icon(
                        onPressed: data.findings.length >= 5
                            ? null
                            : () =>
                                  setState(() => data.findings.add(Finding())),
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: Text(tr('Tambah Baris')),
                      ),
                    ),
                  ],
                ),
                ...data.findings.asMap().entries.map(
                  (entry) => FindingEditor(
                    index: entry.key,
                    finding: entry.value,
                    pics: store.pics,
                    onChanged: () => setState(() {}),
                    onRemove: data.findings.length > 1
                        ? () =>
                              setState(() => data.findings.removeAt(entry.key))
                        : null,
                  ),
                ),
                const SizedBox(height: 24),
                const SectionTitle('Catatan Tambahan'),
                TextField(
                  controller: notes,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: tr('Catatan Umum / Kesimpulan'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 32),
                const SectionTitle('Otorisasi Laporan'),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: selectedSignerId,
                          decoration: InputDecoration(
                            labelText: tr('Penanda Tangan PIC'),
                            prefixIcon: Icon(Icons.person_outline, size: 16),
                          ),
                          selectedItemBuilder: (ctx) => store.staff
                              .map(
                                (p) => Text(
                                  '${p.name} (${p.position.isEmpty ? '-' : p.position})',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              )
                              .toList(),
                          items: store.staff
                              .map(
                                (person) => DropdownMenuItem(
                                  value: person.id,
                                  child: Text(
                                    '${person.name} (${person.position.isEmpty ? '-' : person.position})',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) => setState(() {
                            selectedSignerId = value;
                            data.picSignerId = value;
                          }),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('Status Tanda Tangan Digital'),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  (store
                                                  .findStaff(selectedSignerId)
                                                  ?.signature !=
                                              null ||
                                          data.signature != null)
                                      ? Icons.verified_user
                                      : Icons.report_problem_outlined,
                                  size: 18,
                                  color:
                                      (store
                                                  .findStaff(selectedSignerId)
                                                  ?.signature !=
                                              null ||
                                          data.signature != null)
                                      ? MacColors.statusSuccess
                                      : MacColors.statusWarning,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    (store
                                                    .findStaff(selectedSignerId)
                                                    ?.signature !=
                                                null ||
                                            data.signature != null)
                                        ? 'Sertifikat TTD Siap Digunakan'
                                        : 'TTD Belum Tersedia. Laporan akan tetap valid tapi tanpa verifikasi QR.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          (store
                                                      .findStaff(
                                                        selectedSignerId,
                                                      )
                                                      ?.signature !=
                                                  null ||
                                              data.signature != null)
                                          ? MacColors.statusSuccess
                                          : MacColors.statusWarning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final saved = await saveFormData();
                          if (saved && context.mounted) {
                            showAppSnack(context, tr('Draft inspeksi tersimpan'));
                          }
                        },
                        icon: const Icon(Icons.save_outlined),
                        label: Text(tr('Simpan Draft')),
                      ),
                      FilledButton.icon(
                        onPressed: () async {
                          final saved = await saveFormData();
                          if (saved && context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DocumentationPage(data: data),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(tr('Simpan & Lanjut ke Dokumentasi')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
}

class FindingEditor extends StatelessWidget {
  final int index;
  final Finding finding;
  final List<Pic> pics;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const FindingEditor({
    super.key,
    required this.index,
    required this.finding,
    required this.pics,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 24,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  '${index + 1}.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: TextFormField(
                initialValue: finding.text,
                expands: true,
                maxLines: null,
                minLines: null,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  labelText: tr('Temuan / Masalah'),
                  alignLabelWithHint: true,
                ),
                onChanged: (value) {
                  finding.text = value;
                  onChanged();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue:
                        pics.any((person) => person.id == finding.picId)
                        ? finding.picId
                        : null,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: tr('PIC'),
                      hintText: tr('Pilih PIC dari Master PIC'),
                    ),
                    selectedItemBuilder: (ctx) => pics
                        .map(
                          (p) => Text(
                            p.name,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        )
                        .toList(),
                    items: pics
                        .map(
                          (person) => DropdownMenuItem(
                            value: person.id,
                            child: Text(
                              person.name,
                              style: const TextStyle(fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: pics.isEmpty
                        ? null
                        : (value) {
                            finding.picId = value;
                            onChanged();
                          },
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final result = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        initialDate: finding.target ?? DateTime.now(),
                      );
                      if (result != null) {
                        finding.target = result;
                        onChanged();
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: tr('Target Selesai'),
                      ),
                      child: Text(
                        finding.target == null
                            ? 'Pilih Tanggal'
                            : dates.format(finding.target!),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(
                Icons.remove_circle_outline,
                size: 20,
                color: MacColors.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentationPage extends StatefulWidget {
  final Inspection data;
  const DocumentationPage({super.key, required this.data});
  @override
  State<DocumentationPage> createState() => _DocumentationPageState();
}

class _DocumentationPageState extends State<DocumentationPage> {
  late Inspection data;
  late List<String> images;
  String? legacyComposite;

  bool _isDragging = false;
  bool _saving = false;

  Future<void> _saveDoc(bool finalize) async {
    if (_saving) return;
    setState(() => _saving = true);
    final store = StoreScope.of(context);
    try {
      await _updateCompositeForSave();
      data.isFinalized = finalize;
      await store.saveInspection(data);
      if (!mounted) return;
      showAppSnack(
        context,
        finalize ? 'Inspeksi berhasil disimpan' : 'Draft dokumentasi tersimpan',
      );
      if (finalize) Navigator.popUntil(context, (route) => route.isFirst);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _handleNavigation(String value) async {
    if (_hasUnsavedChanges() && !await _confirmDiscardChanges(context)) return;
    if (context.mounted) _navigateMacMenu(context, value);
  }

  Future<void> _handleBack() async {
    if (_hasUnsavedChanges() && !await _confirmDiscardChanges(context)) return;
    if (context.mounted) Navigator.pop(context);
  }

  bool _hasUnsavedChanges() {
    final currentImages = images;
    final originalImages = widget.data.images;
    if (jsonEncode(currentImages) != jsonEncode(originalImages)) return true;
    return false;
  }

  Widget _buildInspectionPhotoTile(int index, {bool highlighted = false}) {
    final colors = Theme.of(context).colorScheme;
    final buttonStyle = IconButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
    minimumSize: const Size(32, 32),
      padding: EdgeInsets.zero,
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MacMetrics.cardRadius),
        border: Border.all(
          color: highlighted ? colors.primary : colors.outlineVariant,
          width: highlighted ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FutureBuilder<Uint8List>(
            future: ImageStorage.loadImage(images[index]),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Center(child: CircularProgressIndicator());
              }
              return safeImageMemory(snapshot.data!, fit: BoxFit.cover);
            },
          ),
          Positioned(
            left: 4,
            top: 4,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  style: buttonStyle,
                  onPressed: () => _rotatePhoto(index, -90),
                  icon: const Icon(Icons.rotate_left, size: 14),
                  tooltip: tr('Putar kiri'),
                ),
                const SizedBox(width: 2),
                IconButton(
                  style: buttonStyle,
                  onPressed: () => _rotatePhoto(index, 90),
                  icon: const Icon(Icons.rotate_right, size: 14),
                  tooltip: tr('Putar kanan'),
                ),
              ],
            ),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: IconButton(
              style: buttonStyle,
              onPressed: () async {
                final removed = images.removeAt(index);
                await deletePhotoHashIfUnused(
                  StoreScope.of(context),
                  removed,
                  keep: images.toSet(),
                );
                await _updateCompositeForSave();
              },
              icon: const Icon(
                Icons.close,
                color: MacColors.danger,
                size: 14,
              ),
              tooltip: tr('Hapus foto'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rotatePhoto(int index, int degrees) async {
    final oldHash = images[index];
    final newHash = await rotatePhotoHash(oldHash, degrees);
    if (newHash == oldHash || !mounted) return;
    setState(() => images[index] = newHash);
    await deletePhotoHashIfUnused(
      StoreScope.of(context),
      oldHash,
      keep: images.toSet(),
    );
    await _updateCompositeForSave();
  }

  Future<void> _movePhoto(int from, int to) async {
    if (from == to || from < 0 || from >= images.length) return;
    setState(() {
      final item = images.removeAt(from);
      final target = (to > from ? to - 1 : to).clamp(0, images.length);
      images.insert(target, item);
    });
    await _updateCompositeForSave();
  }

  Future<void> _updateCompositeForSave() async {
    // Migrate any base64 in images to files (hash-based filenames)
    final migrated = <String>[];
    for (final img in images) {
      if (img.length != 64 || !RegExp(r'^[a-fA-F0-9]+$').hasMatch(img)) {
        // Not a hash, likely base64 or other
        try {
          final hash = await ImageStorage.saveImage(img);
          if (hash.isNotEmpty) migrated.add(hash);
        } catch (_) {
          migrated.add(img);
        }
      } else {
        // Already a hash filename
        migrated.add(img);
      }
    }
    images = migrated;
    data.images = List<String>.from(images);

    final source = <String>[];
    if (legacyComposite != null) {
      // legacyComposite is base64 or hash; if base64, convert to hash.
      // A malformed legacy value must not abort composite generation.
      try {
        if (legacyComposite!.startsWith('data:image')) {
          final hash = await ImageStorage.saveImage(legacyComposite!);
          if (hash.isNotEmpty) source.add(hash);
        } else {
          source.add(legacyComposite!);
        }
      } catch (_) {}
    }
    source.addAll(images);
    data.compositeImage = await combineImagesToGrid(source);
  }

  Future<void> _addImageBytes(Uint8List bytes) async {
    if (images.length >= 9) return;
    final hash = await ImageStorage.saveImage(base64Encode(bytes));
    if (hash.isEmpty) return;
    setState(() {
      images.add(hash);
    });
  }

  Future<void> _addFiles(List<XFile> files) async {
    final available = 9 - images.length;
    final selected = files.take(available);
    for (final file in selected) {
      final bytes = await file.readAsBytes();
      await _addImageBytes(bytes);
    }
  }

  Future<void> _pasteImage() async {
    final bytes = await Pasteboard.image;
    if (bytes != null) await _addImageBytes(bytes);
  }

  @override
  void initState() {
    super.initState();
    data = Inspection.fromJson(widget.data.toJson());
    images = List<String>.from(data.images);
    if (images.isEmpty && data.compositeImage.isNotEmpty) {
      legacyComposite = data.compositeImage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final unit = store.findUnit(data.unitId)?.name ?? '-';
    return PopScope(
      canPop: !_hasUnsavedChanges(),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscardChanges(context);
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyV, control: true): _pasteImage,
          const SingleActivator(LogicalKeyboardKey.keyV, meta: true): _pasteImage,
          const SingleActivator(LogicalKeyboardKey.escape): _handleBack,
        },
        child: Focus(
          autofocus: true,
          child: MacScaffold(
            selected: 'Inspeksi Bulanan',
            onSelected: _handleNavigation,
            title: tr('Dokumentasi'),
            subtitle: tr('Halaman 2 · Evidence'),
            body: DropTarget(
              onDragEntered: (detail) => setState(() => _isDragging = true),
              onDragExited: (detail) => setState(() => _isDragging = false),
              onDragDone: (detail) {
                setState(() => _isDragging = false);
                _addFiles(detail.files);
              },
              child: Container(
                color: _isDragging
                    ? navy.withValues(alpha: 0.08)
                    : Colors.transparent,
                child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('Dokumentasi Inspeksi'),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Hari / Tanggal: ${dates.format(data.date)}',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Inspeksi BUJP ke Unit: $unit',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final heading = Text(
                              legacyComposite == null
                                  ? 'Gambar Dokumentasi (${images.length}/9)'
                                  : 'Dokumentasi lama (gambar gabungan)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            );
                            final actions = Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: images.length >= 9
                                      ? null
                                      : _pasteImage,
                                  icon: const Icon(
                                    Icons.content_paste,
                                    size: 16,
                                  ),
                                  label: Text(tr('Paste (Ctrl+V)')),
                                ),
                                FilledButton.icon(
                                  onPressed: images.length >= 9
                                      ? null
                                      : () async {
                                          final result = await FilePicker
                                              .platform
                                              .pickFiles(
                                                type: FileType.image,
                                                allowMultiple: true,
                                                withData: true,
                                              );
                                          if (result == null) return;
                                          final files = <XFile>[];
                                          for (final f in result.files) {
                                            if (f.bytes != null) {
                                              files.add(XFile.fromData(f.bytes!));
                                            } else if (f.path != null) {
                                              // Desktop picker may return a path only.
                                              files.add(XFile(f.path!));
                                            }
                                          }
                                          await _addFiles(files);
                                        },
                                  icon: const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 16,
                                  ),
                                  label: Text(tr('Pilih Gambar')),
                                ),
                              ],
                            );
                            if (constraints.maxWidth < 720) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  heading,
                                  const SizedBox(height: 10),
                                  actions,
                                ],
                              );
                            }
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [heading, actions],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        if (legacyComposite != null && images.isEmpty)
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                MacMetrics.cardRadius,
                              ),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: FutureBuilder<Uint8List>(
                                future: ImageStorage.loadImage(
                                  legacyComposite!,
                                ),
                                builder: (context, snapshot) {
                                  if (!snapshot.hasData) {
                                    return Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  return safeImageMemory(
                                    snapshot.data!,
                                    fit: BoxFit.cover,
                                  );
                                },
                              ),
                            ),
                          )
                        else if (images.isEmpty)
                          const EmptyState(
                            'Belum ada dokumentasi.\nKlik "Pilih Gambar" atau "Paste" dari clipboard.',
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 320,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                  childAspectRatio: 1.4,
                                ),
                            itemCount: images.length,
                            itemBuilder: (context, index) {
                              return LongPressDraggable<int>(
                                data: index,
                                feedback: SizedBox(
                                  width: 200,
                                  height: 140,
                                  child: Opacity(
                                    opacity: 0.85,
                                    child: FutureBuilder<Uint8List>(
                                      future: ImageStorage.loadImage(
                                        images[index],
                                      ),
                                      builder: (context, snapshot) => snapshot.hasData
                                          ? safeImageMemory(
                                              snapshot.data!,
                                              fit: BoxFit.cover,
                                            )
                                          : Center(
                                              child: Icon(Icons.image),
                                            ),
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.3,
                                  child: _buildInspectionPhotoTile(index),
                                ),
                                child: DragTarget<int>(
                                  onAcceptWithDetails: (details) =>
                                      _movePhoto(details.data, index),
                                  builder: (context, candidate, rejected) =>
                                      _buildInspectionPhotoTile(
                                    index,
                                    highlighted: candidate.isNotEmpty,
                                  ),
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: 32),
                        const Divider(),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _handleBack,
                              icon: const Icon(Icons.arrow_back, size: 16),
                              label: Text(tr('Kembali')),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                await _updateCompositeForSave();
                                if (context.mounted) openPdf(context, data);
                              },
                              icon: const Icon(
                                Icons.picture_as_pdf_outlined,
                                size: 16,
                              ),
                              label: Text(tr('Preview PDF')),
                            ),
                            OutlinedButton.icon(
                              onPressed: _saving ? null : () => _saveDoc(false),
                              icon: _saving
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 16),
                              label: Text(tr(_saving ? 'Menyimpan...' : 'Simpan Draft')),
                            ),
                            FilledButton.icon(
                              onPressed: _saving ? null : () => _saveDoc(true),
                              icon: _saving
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 16),
                              label: Text(
                                tr(_saving ? 'Menyimpan...' : 'Simpan Laporan'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  final String text;
  const EmptyState(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
    ),
  );
}

Future<Uint8List?> pickImage() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
  );
  final bytes = result?.files.single.bytes;
  if (bytes == null) return null;

  // Auto-crop white margins
  final image = img.decodeImage(bytes);
  if (image == null) return bytes;

  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;

  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      // If not near-white (assuming 240+ is white-ish)
      if (pixel.r < 245 || pixel.g < 245 || pixel.b < 245) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }

  if (maxX == -1) return bytes; // All white?

  // Add 2% padding
  final padW = (image.width * 0.02).toInt();
  final padH = (image.height * 0.02).toInt();

  final cropX = (minX - padW).clamp(0, image.width - 1);
  final cropY = (minY - padH).clamp(0, image.height - 1);
  final cropW = (maxX - minX + 1 + padW * 2).clamp(1, image.width - cropX);
  final cropH = (maxY - minY + 1 + padH * 2).clamp(1, image.height - cropY);

  final cropped = img.copyCrop(
    image,
    x: cropX,
    y: cropY,
    width: cropW,
    height: cropH,
  );
  return Uint8List.fromList(img.encodePng(cropped));
}

Future<void> deleteConfirm(
  BuildContext context,
  String label,
  Future<void> Function() action,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Konfirmasi')),
      content: Text('${tr('Hapus')} $label?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(tr('Hapus')),
        ),
      ],
    ),
  );
  if (result == true) await action();
}

Future<bool> _confirmDiscardChanges(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Perubahan Belum Disimpan')),
      content: Text(tr('Apakah Anda yakin ingin membuang semua perubahan?')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Buang Perubahan')),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showInfo(BuildContext context, String text) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tr('Tutup')),
        ),
      ],
    ),
  );
}

bool isValidImageBytes(Uint8List bytes) {
  if (bytes.length < 8) return false;
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return true; // PNG
  }
  if (bytes[0] == 0xFF && bytes[1] == 0xD8) return true; // JPEG
  if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) return true; // GIF
  if (bytes.length > 11 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return true; // WEBP
  }
  // Format lain yang didukung package `image` (mis. BMP) tetap dianggap valid.
  try {
    return img.decodeImage(bytes) != null;
  } catch (_) {
    return false;
  }
}

void showAppSnack(
  BuildContext context,
  String text, {
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 4),
      persist: false,
      action: action ??
          SnackBarAction(
            label: tr('Tutup'),
            onPressed: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
          ),
    ),
  );
}

Widget safeImageMemory(
  Uint8List bytes, {
  BoxFit? fit,
  double? width,
  double? height,
}) {
  if (!isValidImageBytes(bytes)) {
    return Center(child: Icon(Icons.broken_image, size: 28));
  }
  return Image.memory(
    bytes,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, _, _) =>
        Center(child: Icon(Icons.broken_image, size: 28)),
  );
}

class ImageStorage {
  static Future<String> get _localPath async {
    final directory = await getApplicationSupportDirectory();
    return directory.path;
  }

  static Future<File> _localFile(String name) async {
    final path = await _localPath;
    final dir = Directory(p.join(path, 'images'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return File(p.join(dir.path, name));
  }

  static Future<String> saveImage(String base64Data) async {
    final bytes = base64Decode(base64Data);
    if (!isValidImageBytes(bytes)) return '';
    final hash = sha256.convert(bytes).toString();
    final file = await _localFile('$hash.png');
    if (!await file.exists()) {
      await file.writeAsBytes(bytes);
    }
    return hash;
  }

  static Future<String?> loadImageFilename(String hash) async {
    final path = await _localPath;
    final file = File(p.join(path, 'images', '$hash.png'));
    if (await file.exists()) {
      return hash;
    }
    return null;
  }

  static final Map<String, Uint8List> _cache = {};
  static const int _maxCache = 32;

  static void _remember(String key, Uint8List bytes) {
    if (bytes.isEmpty || _cache.containsKey(key)) return;
    if (_cache.length >= _maxCache) _cache.remove(_cache.keys.first);
    _cache[key] = bytes;
  }

  static Future<Uint8List> loadImage(String input) async {
    final cached = _cache[input];
    if (cached != null) return cached;

    late Uint8List result;
    if (input.length == 64 && RegExp(r'^[a-fA-F0-9]+$').hasMatch(input)) {
      // Likely hash filename
      final path = await _localPath;
      final file = File(p.join(path, 'images', '$input.png'));
      if (await file.exists()) {
        result = await file.readAsBytes();
        _remember(input, result);
        return result;
      }
    }
    if (input.startsWith('file://')) {
      final path = input.substring(7);
      final file = File(path);
      if (await file.exists()) {
        result = await file.readAsBytes();
        _remember(input, result);
        return result;
      }
    }
    try {
      result = base64Decode(input);
    } catch (_) {
      result = Uint8List(0);
    }
    _remember(input, result);
    return result;
  }

  static Future<void> deleteImage(String hash) async {
    _cache.remove(hash);
    final file = await _localFile('$hash.png');
    if (await file.exists()) await file.delete();
  }
}

// Putar foto 90° dan simpan sebagai byte PNG baru (lossless).
Future<String> rotatePhotoHash(String hash, int degrees) async {
  final bytes = await ImageStorage.loadImage(hash);
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return hash;
  final rotated = img.copyRotate(decoded, angle: degrees);
  // JPEG kualitas tinggi lebih aman dibaca Flutter daripada PNG hasil
  // package `image` (yang pernah membuat thumbnail rusak setelah rotasi).
  return ImageStorage.saveImage(
    base64Encode(img.encodeJpg(rotated, quality: 95)),
  );
}

// Hapus hash lama hanya jika tidak dipakai di data tersimpan/form lain.
Future<void> deletePhotoHashIfUnused(
  AppStore store,
  String hash, {
  Set<String> keep = const {},
}) async {
  if (keep.contains(hash)) return;
  final used = store.inspections.any(
        (item) => item.images.contains(hash) || item.compositeImage == hash,
      ) ||
      store.slaEvidences.any(
        (item) => item.points.any((point) => point.fotos.contains(hash)),
      );
  if (!used) await ImageStorage.deleteImage(hash);
}

Future<String> combineImagesToGrid(List<String> base64OrPathList) async {
  if (base64OrPathList.isEmpty) return '';

  final List<img.Image> decodedImages = [];
  for (final input in base64OrPathList) {
    try {
      final bytes = await ImageStorage.loadImage(input);
      final decoded = img.decodeImage(bytes);
      if (decoded != null) decodedImages.add(decoded);
    } catch (_) {}
  }

  if (decodedImages.isEmpty) return '';

  final totalImages = decodedImages.length > 9 ? 9 : decodedImages.length;

  // Fit image inside box. Preserve aspect ratio; never stretch image.
  img.Image fitInside(img.Image source, int boxWidth, int boxHeight) {
    final sourceAspect = source.width / source.height;
    var targetWidth = boxWidth;
    var targetHeight = (boxWidth / sourceAspect).round();

    if (targetHeight > boxHeight) {
      targetHeight = boxHeight;
      targetWidth = (boxHeight * sourceAspect).round();
    }

    targetWidth = targetWidth.clamp(1, boxWidth);
    targetHeight = targetHeight.clamp(1, boxHeight);

    if (targetWidth == source.width && targetHeight == source.height) {
      return source;
    }

    return img.copyResize(
      source,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.cubic,
    );
  }

  // One photo: keep full photo ratio and center it on canvas.
  if (totalImages == 1) {
    const canvasWidth = 1800;
    const horizontalMargin = 16;
    final resized = fitInside(
      decodedImages[0],
      canvasWidth - horizontalMargin * 2,
      2200,
    );
    final canvas = img.Image(
      width: canvasWidth,
      height: resized.height + horizontalMargin * 2,
    );
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(
      canvas,
      resized,
      dstX: (canvasWidth - resized.width) ~/ 2,
      dstY: horizontalMargin,
    );
    return base64Encode(img.encodePng(canvas));
  }

  // Use equal cells. Odd final photo stays same size as other photos.
  final bool isThreeCol = totalImages >= 7;
  final int cols = isThreeCol ? 3 : 2;
  final int gridGap = isThreeCol ? 16 : 20;

  // Calculate optimal cell size based on largest photo, bounded
  int maxSourceWidth = 0;
  int maxSourceHeight = 0;
  for (final img in decodedImages) {
    if (img.width > maxSourceWidth) maxSourceWidth = img.width;
    if (img.height > maxSourceHeight) maxSourceHeight = img.height;
  }

  // Scale to fit within reasonable bounds while preserving aspect ratio
  const maxCell = 900;
  final scale = (maxSourceWidth > maxSourceHeight)
      ? maxSourceWidth / maxCell
      : maxSourceHeight / (maxCell * 0.75);

  final cellWidth = (maxSourceWidth / scale).round().clamp(100, maxCell);
  final cellHeight = (maxSourceHeight / scale).round().clamp(100, (maxCell * 0.75).toInt());
  final rows = (totalImages + cols - 1) ~/ cols;
  final int canvasWidth = cellWidth * cols + gridGap * (cols + 1);
  final int canvasHeight = cellHeight * rows + gridGap * (rows + 1);

  final canvas = img.Image(width: canvasWidth, height: canvasHeight);
  img.fill(canvas, color: img.ColorRgb8(255, 255, 255));

  for (int i = 0; i < totalImages; i++) {
    final int row = i ~/ cols;
    final int column = i % cols;
    final int y = gridGap + row * (cellHeight + gridGap);

    final resized = fitInside(decodedImages[i], cellWidth, cellHeight);

    final bool isLoneLast = totalImages % cols == 1 && i == totalImages - 1;
    final int x = isLoneLast
        ? (canvasWidth - resized.width) ~/ 2
        : gridGap +
              column * (cellWidth + gridGap) +
              (cellWidth - resized.width) ~/ 2;
    final int centeredY = y + (cellHeight - resized.height) ~/ 2;

    img.compositeImage(canvas, resized, dstX: x, dstY: centeredY);
  }

  return base64Encode(img.encodePng(canvas));
}

/// A4-proportioned Evidence SLA photo grid built from ORIGINAL photo bytes.
///
/// No re-encoding: the pdf package embeds JPEGs byte-for-byte, which also
/// avoids failures from the `image` decoder on clipboard photos. Heights
/// follow the Word reference: 6.85 cm for <=6 photos (2 rows x 3 cols),
/// 4.50 cm for 7-12 photos (3 rows x 4 cols). Margin narrow = 1.27 cm.
pw.Widget buildSlaPhotoGridWidget(List<Uint8List> photos) {
  // Area foto 523pt (A4 margin 36), gap 5pt. Baris sebelum terakhir tetap
  // 259x194 (4:3); baris terakhir menyesuaikan sisa ruang & di-center.
  const double gap = 5;
  const double availableWidth = 523;
  const double headerReserve = 3 * 31.7 + 10;
  const double bottomReserve = 10;

  final providers = [
    for (final bytes in photos)
      if (isValidImageBytes(bytes)) pw.MemoryImage(bytes),
  ];
  if (providers.isEmpty) return pw.SizedBox();

  double aspectOf(pw.MemoryImage im) {
    final w = (im.width ?? im.height ?? 1).toDouble();
    final hRaw = im.height ?? 1;
    final h = (hRaw <= 0 ? 1 : hRaw).toDouble();
    return w / h;
  }

  final availableHeight = (PdfPageFormat.a4.height -
          72 -
          headerReserve -
          bottomReserve)
      .clamp(200.0, 1000.0)
      .toDouble();

  // Tepat 2 foto: 1 kolom x 2 baris, lebar penuh, contain, center vertikal.
  if (providers.length == 2) {
    final h1 = availableWidth / aspectOf(providers[0]);
    final h2 = availableWidth / aspectOf(providers[1]);
    final scale = (h1 + h2 + gap) > availableHeight
        ? (availableHeight - gap) / (h1 + h2)
        : 1.0;
    final heights = [h1 * scale, h2 * scale];
    final used = heights[0] + heights[1] + gap;
    final free = ((availableHeight - used) / 2).clamp(0.0, 400.0).toDouble();
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(height: free),
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) pw.SizedBox(height: gap),
          pw.SizedBox(
            width: availableWidth,
            height: heights[i],
            child: pw.Center(
              child: pw.Image(providers[i], fit: pw.BoxFit.contain),
            ),
          ),
        ],
        pw.SizedBox(height: free),
      ],
    );
  }

  final groups = <List<int>>[];
  for (var start = 0; start < providers.length; start += 2) {
    final end = start + 2 > providers.length ? providers.length : start + 2;
    groups.add(List<int>.generate(end - start, (k) => start + k));
  }

  final lastIndex = groups.length - 1;
  final fixedUsed = lastIndex * 194.0 + gap * lastIndex;
  final rowWidths = <List<double>>[];
  final heights = <double>[];
  for (var r = 0; r < groups.length; r++) {
    final group = groups[r];
    if (r < lastIndex) {
      rowWidths.add(List<double>.filled(group.length, 259));
      heights.add(194);
      continue;
    }

    final remaining =
        (availableHeight - fixedUsed).clamp(80.0, 1000.0).toDouble();
    if (group.length == 1) {
      rowWidths.add([availableWidth]);
      final natural = availableWidth / aspectOf(providers[group.first]);
      final height =
          (natural > remaining ? remaining : natural).clamp(80.0, 600.0);
      heights.add(height);
    } else {
      rowWidths.add(List<double>.filled(group.length, 259));
      final smallestAspect = group
          .map((i) => aspectOf(providers[i]))
          .reduce((a, b) => a < b ? a : b);
      final natural = 259 / smallestAspect;
      heights.add(
        (natural > remaining ? remaining : natural).clamp(80.0, 600.0),
      );
    }
  }

  final rows = <pw.Widget>[];
  for (var r = 0; r < groups.length; r++) {
    final group = groups[r];
    final height = heights[r];
    if (group.length == 1) {
      rows.add(
        pw.SizedBox(
          width: availableWidth,
          height: height,
          child: pw.Center(
            child: pw.Image(providers[group.first], fit: pw.BoxFit.contain),
          ),
        ),
      );
    } else {
      rows.add(
        pw.SizedBox(
          width: availableWidth,
          height: height,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              for (var k = 0; k < group.length; k++)
                pw.SizedBox(
                  width: rowWidths[r][k],
                  height: height,
                  child: pw.Center(
                    child: pw.Image(
                      providers[group[k]],
                      fit: pw.BoxFit.contain,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (r < groups.length - 1) rows.add(pw.SizedBox(height: gap));
  }

  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: rows,
  );
}

Future<void> _openPdfForManualPrint(
  BuildContext context,
  Uint8List bytes,
  String name,
  String message,
) async {
  final dir = await getApplicationSupportDirectory();
  final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final file = File(p.join(dir.path, '$safeName.pdf'));
  await file.writeAsBytes(bytes);
  await openFileWithOs(file.path);
  if (context.mounted) {
    showAppSnack(context, message);
  }
}

// Print sengaja tidak memakai plugin `printing`: printer jaringan kantor bisa
// menggantung di CreateDC/StartDoc. PDF dibuka di viewer OS yang menangani
// printer jaringan lewat spooler Windows.
Future<void> printPdfBytes(
  BuildContext context,
  Uint8List bytes,
  String name,
) async {
  await _openPdfForManualPrint(
    context,
    bytes,
    name,
    'PDF dibuka di aplikasi default untuk dicetak',
  );
}

Future<void> sharePdfBytes(Uint8List bytes, String name) async {
  final fileName = name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf';
  await Printing.sharePdf(bytes: bytes, filename: fileName);
}

Future<void> openPdf(BuildContext context, Inspection inspection) async {
  final store = StoreScope.of(context);
  final bytes = await buildPdf(inspection, store);
  if (!context.mounted) return;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PdfPage(bytes: bytes, data: inspection, store: store),
    ),
  );
}

pw.Widget _pdfInfoRow(String number, String label, String value) {
  return pw.Row(
    children: [
      pw.SizedBox(
        width: 15,
        child: pw.Text(number, style: const pw.TextStyle(fontSize: 10)),
      ),
      pw.SizedBox(
        width: 140,
        child: pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
      ),
      pw.SizedBox(
        width: 15,
        child: pw.Text(':', style: const pw.TextStyle(fontSize: 10)),
      ),
      pw.Expanded(
        child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
      ),
    ],
  );
}

pw.Widget _noteItem(String title, String desc) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 6),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 12),
          child: pw.Text(desc, style: const pw.TextStyle(fontSize: 6)),
        ),
      ],
    ),
  );
}

Future<Uint8List> buildPdf(
  Inspection data,
  AppStore store, {
  bool includeSignature = true,
}) async {
  final document = pw.Document();
  final unit = store.findUnit(data.unitId)?.name ?? '-';
  final normal = pw.Font.helvetica();
  final bold = pw.Font.helveticaBold();
  final signerStaff = store.findStaff(data.picSignerId);
  final signerName = signerStaff?.name ?? '';
  final signerSignature = data.showSignature
      ? (signerStaff?.signature ?? data.signature)
      : null;

  // Pre-load original photo bytes. The pdf package embeds JPEGs byte-for-byte,
  // so no re-encoding (and no fragile `image` decode) is needed here.
  final photoBytes = <Uint8List>[];
  for (final hash in data.images) {
    final bytes = await ImageStorage.loadImage(hash);
    if (bytes.isNotEmpty) photoBytes.add(bytes);
  }
  // Legacy data may only have a pre-built composite.
  Uint8List legacyBytes = Uint8List(0);
  if (photoBytes.isEmpty && data.compositeImage.isNotEmpty) {
    legacyBytes = await ImageStorage.loadImage(data.compositeImage);
  }

  // Space-filling adaptive grid. Original bytes are embedded directly; photos
  // are enlarged by row height only (never cropped or stretched).
  final usableWidth = PdfPageFormat.a4.width - 42 * 2 - 8;
  const double maxPhotoHeight = 650.0;
  const double gap = 28.35; // 1 cm in pt (1 inch = 72 pt, 1 cm = 72/2.54 = 28.346)
  final providers = <pw.MemoryImage>[];
  for (final bytes in photoBytes) {
    providers.add(pw.MemoryImage(bytes));
  }

  double aspectOf(pw.MemoryImage im) {
    final w = (im.width ?? im.height ?? 1).toDouble();
    final hRaw = im.height ?? 1;
    final h = (hRaw <= 0 ? 1 : hRaw).toDouble();
    return w / h;
  }

  pw.Widget makeRow(List<pw.MemoryImage> slice, double height) {
    final aspects = slice.map(aspectOf).toList();
    final sumA = aspects.fold<double>(0, (s, a) => s + a);
    final gapTotal = gap * (slice.length - 1);
    final maxByWidth = sumA > 0 ? (usableWidth - gapTotal) / sumA : height;
    final h = height > maxByWidth ? maxByWidth : height;
    final cells = <pw.Widget>[];
    for (var j = 0; j < slice.length; j++) {
      if (j > 0) cells.add(pw.SizedBox(width: gap));
      cells.add(
        pw.SizedBox(
          width: h * aspects[j],
          height: h,
          child: pw.Image(slice[j], fit: pw.BoxFit.contain),
        ),
      );
    }
    return pw.SizedBox(
      width: usableWidth,
      height: h,
      child: pw.Center(
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: cells,
        ),
      ),
    );
  }

  List<List<pw.MemoryImage>> planRows(List<pw.MemoryImage> chunk) {
    final n = chunk.length;
    final portraitCount = chunk.where((im) => aspectOf(im) < 1).length;

    // Campuran 2 portrait + 1 landscape: dua di atas, satu di bawah.
    if (n == 3 && portraitCount == 2 && chunk.any((im) => aspectOf(im) >= 1)) {
      return [
        chunk.where((im) => aspectOf(im) < 1).toList(),
        chunk.where((im) => aspectOf(im) >= 1).toList(),
      ];
    }

    // Landscape dan portrait ≤3 foto: semua berdampingan dalam satu baris.
    if (n <= 3) return [chunk];
    if (n == 4 && portraitCount > n / 2) {
      return [
        [chunk[0], chunk[1]],
        [chunk[2], chunk[3]],
      ];
    }
    // 5 foto → 3 + 2; lebih dari itu → 3 foto per baris.
    final rows = <List<pw.MemoryImage>>[];
    for (var i = 0; i < n; i += 3) {
      rows.add(chunk.sublist(i, i + 3 > n ? n : i + 3));
    }
    return rows;
  }

  pw.Widget buildPage(List<pw.MemoryImage> chunk) {
    final rows = planRows(chunk);
    final rowHeights = rows.map((slice) {
      final sumA = slice.map(aspectOf).fold<double>(0, (s, a) => s + a);
      final gapTotal = gap * (slice.length - 1);
      return sumA > 0 ? (usableWidth - gapTotal) / sumA : maxPhotoHeight;
    }).toList();

    final sumHeights = rowHeights.fold<double>(0, (s, h) => s + h);
    final gaps = gap * (rows.length - 1);
    // Kecilkan semua baris hanya bila total tinggi melebihi area.
    final scale = (sumHeights + gaps > maxPhotoHeight && sumHeights > 0)
        ? (maxPhotoHeight - gaps) / sumHeights
        : 1.0;
    final scaledHeights = rowHeights.map((h) => h * scale).toList();
    final contentHeight =
        scaledHeights.fold<double>(0, (s, h) => s + h) + gaps;

    final rowWidgets = <pw.Widget>[];
    for (var i = 0; i < rows.length; i++) {
      rowWidgets.add(makeRow(rows[i], scaledHeights[i]));
      if (i < rows.length - 1) rowWidgets.add(pw.SizedBox(height: gap));
    }

    return pw.SizedBox(
      width: usableWidth,
      height: contentHeight,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.start,
        children: rowWidgets,
      ),
    );
  }

  final docAreas = <pw.Widget>[];
  if (providers.isEmpty) {
    docAreas.add(pw.SizedBox(height: 1));
  } else {
    // Process up to 6 photos per page (3 rows x 2 cols max)
    for (var i = 0; i < providers.length; i += 6) {
      final end = i + 6 > providers.length ? providers.length : i + 6;
      docAreas.add(buildPage(providers.sublist(i, end)));
    }
  }

  final n = data.findings.length;
  final rowH = _pdfRowHeight(n);

  // Payload QR Verifikasi
  String qrPayload = 'TAMESTI DIGITAL VERIFY v1\n';
  if (signerStaff != null) {
    qrPayload += 'Nama: ${signerStaff.name}\n';
    qrPayload += 'Jabatan: ${signerStaff.position}\n';
  }
  qrPayload += 'Unit: $unit\n';
  qrPayload += 'Tanggal: ${dates.format(data.date)}\n';

  if (signerSignature != null) {
    try {
      final sigBytes = base64Decode(signerSignature);
      final hash = sha256.convert(sigBytes).toString().toUpperCase();
      // Format hash agar mudah dibaca: ABCD EFGH ...
      final formattedHash = hash
          .replaceAllMapped(RegExp(r'.{4}'), (match) => '${match.group(0)} ')
          .trim();
      qrPayload += 'SHA256: $formattedHash\n';
      if (store.signer != null) {
        qrPayload += 'SERT: ${store.signer!.fingerprint}';
      }
    } catch (_) {
      qrPayload += 'SHA256: INVALID_DATA';
    }
  }

  // TTD otomatis: QR di tengah slot
  const qrSize = 84.0;
  final sigSlotLeft = _signatureSlotLeft();
  final sigSlotTop = _signatureSlotTop(n);
  final sigLeft = sigSlotLeft + (_pdfSigSlotW - qrSize) / 2;
  final sigTop = sigSlotTop - 4.0; // QR naik 6 pt, jarak atas/bawah seimbang

  pw.Widget renderQr() {
    return pw.Stack(
      alignment: pw.Alignment.center,
      children: [
        pw.SizedBox(
          width: qrSize,
          height: qrSize,
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
            ),
            data: qrPayload,
            drawText: false,
          ),
        ),
        if (store.logoBytes != null)
          pw.Container(
            width: qrSize * 0.22,
            height: qrSize * 0.22,
            decoration: const pw.BoxDecoration(color: PdfColors.white),
            padding: const pw.EdgeInsets.all(1),
            child: pw.Image(
              pw.MemoryImage(store.logoBytes!),
              fit: pw.BoxFit.contain,
            ),
          ),
      ],
    );
  }

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      theme: pw.ThemeData.withFont(base: normal, bold: bold),
      build: (context) {
        final rows = <pw.TableRow>[
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFEFEFEF),
            ),
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: ['NO', 'Temuan', 'PIC', 'Target Waktu\nPenyelesaian']
                .map(
                  (title) => pw.SizedBox(
                    height: 25,
                    child: pw.Center(
                      child: pw.Text(
                        title,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(font: bold, fontSize: 9),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ];

        for (var index = 0; index < data.findings.length; index++) {
          final finding = data.findings[index];
          final picStaff = store.findPic(finding.picId);
          final picText = picStaff == null
              ? ''
              : (picStaff.position.isNotEmpty
                    ? picStaff.position
                    : picStaff.name);
          rows.add(
            pw.TableRow(
              children: [
                pw.SizedBox(
                  height: rowH,
                  child: pw.Center(
                    child: pw.Text(
                      '${index + 1}.',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ),
                ),
                pw.SizedBox(
                  height: rowH,
                  child: pw.Align(
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text(
                        finding.text,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(
                  height: rowH,
                  child: pw.Center(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                      child: pw.Text(
                        picText,
                        textAlign: pw.TextAlign.center,
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(
                  height: rowH,
                  child: pw.Center(
                    child: pw.Text(
                      finding.target == null
                          ? ''
                          : dates.format(finding.target!),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final pageContent = pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(42, 35, 42, 30),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  'INSPEKSI KEAMANAN\nBADAN USAHA JASA PENGAMANAN',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(font: bold, fontSize: 15),
                ),
              ),
              pw.SizedBox(height: 18),
              _pdfInfoRow('1.', 'Hari/Tanggal', fullDates.format(data.date)),
              _pdfInfoRow('2.', 'Inspeksi BUJP ke Unit', unit),
              pw.SizedBox(height: 14),
              pw.Table(
                border: pw.TableBorder.all(width: 1.0),
                columnWidths: {
                  0: const pw.FlexColumnWidth(0.5),
                  1: const pw.FlexColumnWidth(2.5),
                  2: const pw.FlexColumnWidth(1.5),
                  3: const pw.FlexColumnWidth(1.5),
                },
                children: rows,
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'Catatan Temuan :',
                style: pw.TextStyle(font: bold, fontSize: 10),
              ),
              pw.Container(
                width: double.infinity,
                height: 112,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.0)),
                child: pw.Text(
                  data.notes,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
              pw.SizedBox(height: 24),
              pw.SizedBox(
                height: _sigFooterH,
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Keterangan :',
                            style: pw.TextStyle(font: bold, fontSize: 6),
                          ),
                          pw.SizedBox(height: 4),
                          _noteItem(
                            '1. Kolom Temuan :',
                            'Temuan yang didapatkan oleh Manajemen BUJP',
                          ),
                          _noteItem(
                            '2. Kolom PIC :',
                            'Penanggung jawab yang mendapatkan disposisi dari Manajemen BUJP',
                          ),
                          _noteItem(
                            '3. Kolom Target Waktu Penyelesaian :',
                            'Tanggal temuan selesai ditindaklanjuti',
                          ),
                          _noteItem(
                            '4. Catatan temuan :',
                            'Di isi dengan keterangan temuan',
                          ),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      flex: 4,
                      child: pw.Column(
                        children: [
                          pw.Text(
                            'Mengetahui,',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            store.companyName,
                            style: pw.TextStyle(font: bold, fontSize: 9),
                            textAlign: pw.TextAlign.center,
                          ),
                          pw.SizedBox(height: 2),
                          pw.SizedBox(
                            width: _pdfSigSlotW,
                            height: _pdfSigSlotH,
                          ),
                          pw.SizedBox(height: 2),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
        return pw.Stack(
          children: [
            pw.Positioned.fill(child: pageContent),
            if (includeSignature && signerSignature != null)
              pw.Positioned(left: sigLeft, top: sigTop, child: renderQr()),
            if (includeSignature &&
                (signerName.isNotEmpty || signerSignature != null))
              pw.Positioned(
                left: sigSlotLeft,
                top: sigSlotTop + _sigNameTop,
                child: pw.SizedBox(
                  width: _pdfSigSlotW,
                  child: pw.Text(
                    signerName.isEmpty ? '________________' : signerName,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: bold, fontSize: 9),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  for (var pageIndex = 0; pageIndex < docAreas.length; pageIndex++) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(42, 35, 42, 35),
        theme: pw.ThemeData.withFont(base: normal, bold: bold),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  'DOKUMENTASI INSPEKSI KEAMANAN\nBADAN USAHA JASA PENGAMANAN',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(font: bold, fontSize: 15),
                ),
              ),
              pw.SizedBox(height: 14),
              _pdfInfoRow('1.', 'Hari/Tanggal', fullDates.format(data.date)),
              pw.SizedBox(height: 4),
              _pdfInfoRow('2.', 'Inspeksi BUJP ke Unit', unit),
              pw.SizedBox(height: 14),
              if (providers.isNotEmpty)
                pw.Container(
                  width: double.infinity,
                  decoration:
                      pw.BoxDecoration(border: pw.Border.all(width: 0.7)),
                  padding: const pw.EdgeInsets.all(4),
                  child: docAreas[pageIndex],
                )
              else if (legacyBytes.isNotEmpty)
                pw.Container(
                  width: double.infinity,
                  decoration:
                      pw.BoxDecoration(border: pw.Border.all(width: 0.7)),
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Image(
                    pw.MemoryImage(legacyBytes),
                    width: PdfPageFormat.a4.width - 42 * 2 - 8,
                    fit: pw.BoxFit.contain,
                  ),
                ),
              if (photoBytes.isEmpty && legacyBytes.isEmpty)
                pw.Expanded(
                  child: pw.Center(
                    child: pw.Text('Tidak ada gambar dokumentasi.'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
  final bytes = await document.save();
  if (includeSignature && store.signer != null) {
    return await store.signer!.signPdf(
      bytes,
      reason: 'Laporan Inspeksi BUJP',
      location: unit,
      name: store.companyName,
    );
  }
  return bytes;
}

Future<void> openFileWithOs(String path) async {
  try {
    if (Platform.isWindows) {
      await Process.start('explorer.exe', [path]);
    } else if (Platform.isMacOS) {
      await Process.start('open', [path]);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [path]);
    }
  } catch (_) {
    // Gagal membuka tidak boleh mengganggu aplikasi.
  }
}

class PdfPage extends StatefulWidget {
  final Uint8List bytes;
  final Inspection data;
  final AppStore store;
  const PdfPage({
    super.key,
    required this.bytes,
    required this.data,
    required this.store,
  });

  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  int _rev = 0;
  late Uint8List _currentBytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _currentBytes = widget.bytes;
  }

  Future<void> _toggleSignature(bool show) async {
    widget.data.showSignature = show;
    final bytes = await widget.store.runBusy(
      () => buildPdf(widget.data, widget.store),
    );
    await widget.store.saveInspection(widget.data);
    setState(() {
      _currentBytes = bytes;
      _rev++;
    });
  }

  Future<void> _savePdf() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _savePdfInner();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePdfInner() async {
    final unit = widget.store.findUnit(widget.data.unitId)?.name ?? '-';
    final month = DateFormat('MMMM yyyy', 'id_ID').format(widget.data.date);
    var base = 'INSPEKSI BUJP $unit $month';
    base = base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final suggestedName = '$base.pdf';

    // file_picker menulis byte langsung ke folder pilihan user di desktop dan
    // ke storage aplikasi di Android/iOS. Uri.parse merusak path Windows
    // (mis. "C:\..."), dan argumen bytes wajib di mobile.
    final result = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan PDF',
      fileName: suggestedName,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      bytes: _currentBytes,
    );
    if (result == null) return;

    // Windows tidak menambahkan ekstensi otomatis bila user mengganti nama
    // di dialog. Pastikan file akhir tetap berekstensi .pdf.
    var savedPath = result;
    var savedName = p.basename(result);
    if (File(result).existsSync() &&
        p.extension(result).toLowerCase() != '.pdf') {
      final dir = p.dirname(result);
      final stem = p.basenameWithoutExtension(result);
      var target = p.join(dir, '$stem.pdf');
      var counter = 2;
      while (File(target).existsSync()) {
        target = p.join(dir, '$stem $counter.pdf');
        counter++;
      }
      await File(result).rename(target);
      savedPath = target;
      savedName = p.basename(target);
    }

    final savedFile = File(savedPath);
    final canOpen = savedFile.existsSync();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${tr('PDF disimpan')}: $savedName'),
        duration: const Duration(seconds: 4),
        persist: false,
        action: canOpen
            ? SnackBarAction(
                label: tr('Buka'),
                onPressed: () =>
                    widget.store.runBusy(() => openFileWithOs(savedPath)),
              )
            : SnackBarAction(
                label: tr('Tutup'),
                onPressed: () =>
                    ScaffoldMessenger.of(context).hideCurrentSnackBar(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signer = widget.store.findStaff(widget.data.picSignerId);
    final hasSig = (signer?.signature != null || widget.data.signature != null);

    return Scaffold(
      body: MacShell(
        selected: 'Inspeksi Bulanan',
        onSelected: (value) => _navigateMacMenu(context, value),
        title: tr('Preview PDF'),
        actions: [
          IconButton(
            onPressed: () =>
                printPdfBytes(context, _currentBytes, 'EVIDENCE INSPEKSI'),
            icon: const Icon(Icons.print, size: 18),
            tooltip: tr('Print PDF'),
          ),
          IconButton(
            onPressed: () => sharePdfBytes(_currentBytes, 'EVIDENCE INSPEKSI'),
            icon: const Icon(Icons.share, size: 18),
            tooltip: tr('Bagikan PDF'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _saving ? null : _savePdf,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_alt, size: 16),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan PDF'),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              Text(tr('Tampilkan TTD'), style: TextStyle(fontSize: 12)),
              const SizedBox(width: 8),
              Switch(
                value: widget.data.showSignature && hasSig,
                onChanged: hasSig ? _toggleSignature : null,
              ),
              if (!hasSig)
                Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Tooltip(
                    message: 'PIC belum memiliki TTD di Master Staff',
                    child: Icon(
                      Icons.info_outline,
                      size: 16,
                      color: MacColors.statusWarning,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
        ],
        child: _ZoomablePdfPreview(
          build: (_) async => _currentBytes,
          cacheKey: _rev,
        ),
      ),
    );
  }
}

// --- Halaman Evidence SLA ---

class SlaEvidenceListPage extends StatefulWidget {
  const SlaEvidenceListPage({super.key});

  @override
  State<SlaEvidenceListPage> createState() => _SlaEvidenceListPageState();
}

class _SlaEvidenceListPageState extends State<SlaEvidenceListPage> {
  String query = '';
  String selectedPeriod = 'all';

  String periodKey(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}';

  String periodLabel(String key) {
    if (key == 'all') return 'Semua periode';
    final parts = key.split('-');
    return DateFormat('MMMM yyyy', 'id_ID')
        .format(DateTime(int.parse(parts[0]), int.parse(parts[1])));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final all = store.slaEvidences.toList()
      ..sort((a, b) => b.bulan.compareTo(a.bulan));
    final periods = <String>{...all.map((e) => periodKey(e.bulan))}.toList()
      ..sort((a, b) => b.compareTo(a));
    final q = query.trim().toLowerCase();
    final evidences = all.where((e) {
      final matchQuery = q.isEmpty ||
          e.lokasi.toLowerCase().contains(q) ||
          e.bulanLabel.toLowerCase().contains(q);
      final matchPeriod =
          selectedPeriod == 'all' || periodKey(e.bulan) == selectedPeriod;
      return matchQuery && matchPeriod;
    }).toList();

    return MacScaffold(
      selected: 'Evidence SLA Bulanan',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Evidence SLA'),
      subtitle: tr('Daftar Laporan'),
      actions: [
        FilledButton.icon(
          onPressed: () {
            final newEv = SlaEvidence(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              lokasi: '',
            );
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SlaEvidenceFormPage(data: newEv),
              ),
            ).then((_) => setState(() {}));
          },
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('Tambah')),
        ),
        const SizedBox(width: 8),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 760;
                final searchField = TextField(
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search, size: 17),
                    hintText: tr('Cari lokasi/bulan...'),
                  ),
                  onChanged: (value) => setState(() => query = value),
                );
                final periodField = DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedPeriod,
                  decoration: InputDecoration(
                    labelText: tr('Periode'),
                    prefixIcon: Icon(Icons.calendar_month_outlined, size: 17),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(tr('Semua periode')),
                    ),
                    ...periods.map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(
                          periodLabel(value),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => selectedPeriod = value ?? 'all'),
                );
                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 10),
                      periodField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    SizedBox(width: 210, child: periodField),
                  ],
                );
              },
            ),
          ),
          Expanded(
            child: evidences.isEmpty
                ? const EmptyState('Belum ada laporan Evidence SLA.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    itemCount: evidences.length,
                    itemBuilder: (_, index) {
                      final ev = evidences[index];
                      final createdLabel =
                          DateFormat('dd MMM yyyy', 'id_ID').format(ev.updatedAt);
                      final statusLabel = ev.isFinalized ? 'Selesai' : 'Draft';
                      final palette = _cardPalette(context);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: palette.bg,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            MacMetrics.cardRadius,
                          ),
                          side: BorderSide(color: palette.outline),
                        ),
                        child: ListTile(
                          title: Text(
                            'EVIDENCE SLA ${ev.lokasi.toUpperCase()} ${ev.bulanLabel.toUpperCase()}',
                            style: TextStyle(
                              color: palette.onSurface,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '$createdLabel - $statusLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: tr('Lihat PDF'),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SlaPdfPage(data: ev),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  color: MacColors.danger,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                tooltip: tr('Edit'),
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          SlaEvidenceFormPage(data: ev),
                                    ),
                                  ).then((_) => setState(() {}));
                                },
                              ),
                              IconButton(
                                tooltip: tr('Hapus'),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: MacColors.danger,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text(tr('Hapus Evidence?')),
                                      content: Text(
                                        'Hapus laporan ${ev.bulanLabel}?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: Text(tr('Batal')),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: Text(tr('Hapus')),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    store.slaEvidences
                                        .removeWhere((e) => e.id == ev.id);
                                    await store.saveAll();
                                    setState(() {});
                                  }
                                },
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SlaEvidenceFormPage(data: ev),
                              ),
                            ).then((_) => setState(() {}));
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class SlaEvidenceFormPage extends StatefulWidget {
  final SlaEvidence? data;
  const SlaEvidenceFormPage({this.data, super.key});

  @override
  State<SlaEvidenceFormPage> createState() => _SlaEvidenceFormPageState();
}

class _SlaEvidenceFormPageState extends State<SlaEvidenceFormPage> {
  late SlaEvidence _evidence;
  late DateTime _selectedMonth;
  final _locController = TextEditingController();
  final _dirty = ValueNotifier(false);
  final _pageFocusNode = FocusNode();
  bool _customLocation = false;
  int? _activePointIndex;
  int? _draggingPointIndex;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = widget.data?.bulan ?? DateTime(now.year, now.month, 1);
    _evidence = widget.data ?? SlaEvidence(id: now.millisecondsSinceEpoch.toString(), bulan: _selectedMonth);
    _locController.text = _evidence.lokasi;
  }

  @override
  void dispose() {
    _locController.dispose();
    _dirty.dispose();
    _pageFocusNode.dispose();
    super.dispose();
  }

  void _markDirty() => _dirty.value = true;

  void _selectPoint(int index) {
    _activePointIndex = index;
    _pageFocusNode.requestFocus();
    if (mounted) setState(() {});
  }

  void _pasteActive() {
    final index = _activePointIndex;
    if (index == null) {
      showAppSnack(context, tr('Pilih point dulu sebelum paste'));
      return;
    }
    _pasteImage(index);
  }

  // 0 = tetap di form, 1 = buang & keluar, 2 = simpan draft lalu keluar.
  Future<int> _confirmLeaveForm(BuildContext context) async {
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Perubahan Belum Disimpan')),
        content: Text(tr('Apakah Anda yakin ingin meninggalkan pekerjaan ini?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 1),
            child: Text(tr('Ya')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 0),
            child: Text(tr('Tidak')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 2),
            child: Text(tr('Simpan draft pekerjaan')),
          ),
        ],
      ),
    );
    return result ?? 0;
  }

  Future<void> _save() async {
    if (_saving) return;
    final finalized = await showDialog<bool?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Simpan Evidence SLA')),
        content: Text(tr('Simpan laporan ini sebagai apa?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: Text(tr('Batal')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Draft')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Selesai')),
          ),
        ],
      ),
    );
    if (finalized == null) return;
    await _saveWithStatus(finalized);
  }

  Future<void> _saveDraftDirect() async {
    if (_saving) return;
    await _saveWithStatus(false);
  }

  Future<void> _saveWithStatus(bool finalized) async {
    setState(() => _saving = true);
    try {
      await _saveInner(finalize: finalized);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveInner({required bool finalize}) async {
    if (_locController.text.isEmpty) {
      showAppSnack(context, tr('Lokasi diperlukan'));
      return;
    }
    _evidence.lokasi = _locController.text.trim();
    _evidence.isFinalized = finalize;
    final store = StoreScope.of(context);
    if (!store.slaEvidences.any((e) => e.id == _evidence.id)) {
      store.slaEvidences.add(_evidence);
    }
    await store.saveAll();
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _generatePdf() async {
    if (_locController.text.trim().isEmpty) {
      showAppSnack(context, tr('Lokasi diperlukan'));
      return;
    }
    if (_evidence.points.every((p) => p.fotos.isEmpty && !p.noActivity)) {
      showAppSnack(context, tr('Belum ada foto untuk PDF'));
      return;
    }
    _evidence.lokasi = _locController.text.trim();
    final done = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SlaPdfPage(data: _evidence),
      ),
    );
    if (done == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _selectMonth() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDate: _selectedMonth,
    );
    if (picked != null) {
      setState(() {
        _selectedMonth = DateTime(picked.year, picked.month, 1);
        _evidence.bulan = _selectedMonth;
        _markDirty();
      });
    }
  }

  Future<void> _openLocationMaster() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LocationPage()),
    );
    if (mounted) setState(() {});
  }

  Widget _buildPointCard(int index) {
    final p = _evidence.points[index];
    final isDragging = _draggingPointIndex == index;

    return DropTarget(
      onDragEntered: (_) {
        _selectPoint(index);
        setState(() => _draggingPointIndex = index);
      },
      onDragExited: (_) => setState(() {
        if (_draggingPointIndex == index) _draggingPointIndex = null;
      }),
      onDragDone: (detail) {
        setState(() => _draggingPointIndex = null);
        if (detail.files.isNotEmpty && !p.noActivity) {
          StoreScope.of(context).runBusy(
            () => _addPhotoFiles(index, detail.files),
          );
        }
      },
      child: GestureDetector(
        onTap: () => _selectPoint(index),
        child: Container(
          color: isDragging
              ? navy.withValues(alpha: 0.12)
              : _activePointIndex == index
                  ? navy.withValues(alpha: 0.06)
                  : Colors.transparent,
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ExpansionTile(
              title: Text(
                'POINT ${index + 1} : ${p.judul}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                p.noActivity
                    ? 'TIDAK ADA KEGIATAN'
                    : '${p.fotos.length}/12 foto · sisa ${12 - p.fotos.length}',
              ),
              trailing: Checkbox(
                value: p.noActivity,
                onChanged: (v) {
                  _selectPoint(index);
                  setState(() {
                    p.noActivity = v ?? false;
                    _markDirty();
                  });
                },
              ),
              children: [
                if (!p.noActivity)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (p.fotos.isNotEmpty)
                          SizedBox(
                            height: 120,
                            child: ReorderableListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: p.fotos.length,
                              onReorderItem: (oldIndex, newIndex) =>
                                  _reorderSlaPhoto(index, oldIndex, newIndex),
                              itemBuilder: (ctx, i) {
                                final hash = p.fotos[i];
                                return Padding(
                                  key: ValueKey('p${index}_f${i}_$hash'),
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Stack(
                                    children: [
                                      FutureBuilder<Uint8List?>(
                                        future: ImageStorage.loadImage(hash),
                                        builder: (context, snap) {
                                          if (snap.hasData && snap.data != null) {
                                            return ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: safeImageMemory(
                                                snap.data!,
                                                width: 100,
                                                height: 100,
                                                fit: BoxFit.cover,
                                              ),
                                            );
                                          }
                                          return Container(
                                            width: 100,
                                            height: 100,
                                            decoration: BoxDecoration(
                                              color: MacColors.secondaryDark,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.photo),
                                          );
                                        },
                                      ),
                                      Positioned(
                                        left: 0,
                                        top: 0,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              style: IconButton.styleFrom(
                                                backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
                                               minimumSize: const Size(32, 32),
                                                 padding: EdgeInsets.zero,
                                               ),
                                               onPressed: () =>
                                                   _rotateSlaPhoto(index, i, -90),
                                               icon: const Icon(
                                                 Icons.rotate_left,
                                                 size: 16,
                                               ),
                                               tooltip: tr('Putar kiri'),
                                             ),
                                             const SizedBox(width: 2),
                                             IconButton(
                                               style: IconButton.styleFrom(
                                                 backgroundColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
                                               minimumSize: const Size(32, 32),
                                                 padding: EdgeInsets.zero,
                                               ),
                                               onPressed: () =>
                                                   _rotateSlaPhoto(index, i, 90),
                                               icon: const Icon(
                                                 Icons.rotate_right,
                                                 size: 16,
                                               ),
                                               tooltip: tr('Putar kanan'),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: IconButton(
                                          icon: const Icon(Icons.remove_circle, color: MacColors.statusError),
                                          onPressed: () async {
                                            final confirm = await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                title: Text(tr('Hapus foto?')),
                                                content: Text(tr('Foto ini akan dihapus dari point.')),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(ctx, false),
                                                    child: Text(tr('Batal')),
                                                  ),
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(ctx, true),
                                                    child: Text(tr('Hapus')),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (confirm != true || !mounted) return;
                                            final removed = p.fotos.removeAt(i);
                                            setState(() => _markDirty());
                                            await deletePhotoHashIfUnused(
                                              StoreScope.of(context),
                                              removed,
                                              keep: _allSlaHashes(),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: p.fotos.length >= 12
                                    ? null
                                    : () => _pickImages(index),
                                icon: const Icon(Icons.add_a_photo, size: 16),
                                label: Text(tr('Upload Foto')),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: p.fotos.length >= 12
                                    ? null
                                    : () => _pasteImage(index),
                                icon: const Icon(Icons.content_paste, size: 16),
                                label: Text(tr('Paste (Ctrl+V)')),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: _showRecoverPhotos,
                              icon: const Icon(Icons.restore, size: 18),
                              tooltip: tr('Pulihkan Foto'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sisa kuota: ${12 - p.fotos.length} foto',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(tr('TIDAK ADA KEGIATAN'), style: TextStyle(color: MacColors.statusError)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<List<String>> _orphanImageHashes() async {
    final dir = await getApplicationSupportDirectory();
    final imagesDir = Directory(p.join(dir.path, 'images'));
    if (!await imagesDir.exists()) return [];
    if (!mounted) return [];

    final store = StoreScope.of(context);
    final referenced = <String>{..._allSlaHashes()};
    for (final item in store.inspections) {
      referenced.addAll(item.images);
      if (item.compositeImage.isNotEmpty) referenced.add(item.compositeImage);
    }
    for (final item in store.slaEvidences) {
      for (final point in item.points) {
        referenced.addAll(point.fotos);
      }
    }

    final orphans = <String>[];
    for (final file in imagesDir.listSync().whereType<File>()) {
      final hash = p.basenameWithoutExtension(file.path);
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) ||
          referenced.contains(hash)) {
        continue;
      }
      try {
        if (isValidImageBytes(await file.readAsBytes())) orphans.add(hash);
      } catch (_) {}
    }
    return orphans..sort();
  }

  Future<void> _showRecoverPhotos() async {
    final dir = await getApplicationSupportDirectory();
    final orphans = await _orphanImageHashes();
    if (!mounted) return;
    if (orphans.isEmpty) {
      showAppSnack(context, tr('Tidak ada foto yang bisa dipulihkan'));
      return;
    }

    var target = _activePointIndex ?? 0;
    final selected = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(tr('Pulihkan Foto')),
          content: SizedBox(
            width: 600,
            height: 420,
            child: Column(
              children: [
                DropdownButtonFormField<int>(
                  initialValue: target,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('Point tujuan')),
                  items: [
                    for (var i = 0; i < _evidence.points.length; i++)
                      DropdownMenuItem<int>(
                        value: i,
                        child: Text(
                          'POINT ${i + 1} : ${_evidence.points[i].judul}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialog(() => target = value);
                  },
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 120,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: orphans.length,
                    itemBuilder: (ctx, i) {
                      final hash = orphans[i];
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.file(
                              File(p.join(dir.path, 'images', '$hash.png')),
                              fit: BoxFit.cover,
                              errorBuilder: (ctx, err, st) => Container(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Checkbox(
                              value: selected.contains(hash),
                              onChanged: (value) => setDialog(() {
                                if (value == true) {
                                  selected.add(hash);
                                } else {
                                  selected.remove(hash);
                                }
                              }),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Batal')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Pulihkan')),
            ),
          ],
        ),
      ),
    );

    if (ok != true || selected.isEmpty || !mounted) return;
    final point = _evidence.points[target];
    final room = 12 - point.fotos.length;
    if (room <= 0) return;
    setState(() {
      point.fotos.addAll(selected.take(room));
      _markDirty();
    });
  }

  Set<String> _allSlaHashes() => {
        for (final point in _evidence.points) ...point.fotos,
      };

  Future<void> _rotateSlaPhoto(
    int pointIndex,
    int photoIndex,
    int degrees,
  ) async {
    final point = _evidence.points[pointIndex];
    final oldHash = point.fotos[photoIndex];
    final newHash = await rotatePhotoHash(oldHash, degrees);
    if (newHash == oldHash || !mounted) return;
    setState(() {
      point.fotos[photoIndex] = newHash;
      _markDirty();
    });
    await deletePhotoHashIfUnused(
      StoreScope.of(context),
      oldHash,
      keep: _allSlaHashes(),
    );
  }

  void _reorderSlaPhoto(int pointIndex, int oldIndex, int newIndex) {
    setState(() {
      final list = _evidence.points[pointIndex].fotos;
      final item = list.removeAt(oldIndex);
      list.insert(newIndex.clamp(0, list.length), item);
      _markDirty();
    });
  }

  Future<void> _addPhotoBytes(int pointIndex, Uint8List bytes) async {
    final point = _evidence.points[pointIndex];
    if (point.noActivity || point.fotos.length >= 12 || bytes.isEmpty) return;
    final hash = await ImageStorage.saveImage(base64Encode(bytes));
    if (hash.isEmpty) return;
    setState(() {
      point.fotos.add(hash);
      _markDirty();
    });
  }

  Future<void> _addPhotoFiles(int pointIndex, List<XFile> files) async {
    final available = 12 - _evidence.points[pointIndex].fotos.length;
    for (final file in files.take(available)) {
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) await _addPhotoBytes(pointIndex, bytes);
    }
  }

  Future<void> _pickImages(int pointIndex) async {
    _selectPoint(pointIndex);
    await StoreScope.of(context).runBusy(() async {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      for (final file in result.files) {
        Uint8List? bytes = file.bytes;
        if (bytes == null && file.path != null) {
          // Desktop file picker can return a path without inline bytes.
          try {
            bytes = await File(file.path!).readAsBytes();
          } catch (_) {}
        }
        if (bytes != null) await _addPhotoBytes(pointIndex, bytes);
      }
    });
  }

  Future<void> _pasteImage(int pointIndex) async {
    _selectPoint(pointIndex);
    await StoreScope.of(context).runBusy(() async {
      final bytes = await Pasteboard.image;
      if (bytes != null && bytes.isNotEmpty) {
        await _addPhotoBytes(pointIndex, bytes);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final locationNames = <String>{
      ...store.locations.map((location) => location.name),
    }.toList()
      ..sort((a, b) => a.compareTo(b));
    final currentLocation = _locController.text.trim();
    final showCustomLocation =
        _customLocation || (currentLocation.isNotEmpty && !locationNames.contains(currentLocation));

    return ValueListenableBuilder<bool>(
      valueListenable: _dirty,
      builder: (context, dirty, _) => PopScope(
        canPop: !dirty,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final action = await _confirmLeaveForm(context);
          if (!context.mounted) return;
          if (action == 1) {
            Navigator.of(context).pop();
          } else if (action == 2) {
            await _saveDraftDirect();
          }
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyV, control: true):
                _pasteActive,
            const SingleActivator(LogicalKeyboardKey.keyV, meta: true):
                _pasteActive,
          },
          child: Focus(
            focusNode: _pageFocusNode,
            autofocus: true,
            child: Scaffold(
              appBar: AppBar(
            title: Text(tr('Evidence SLA')),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: _dirty,
            builder: (ctx, dirty, _) => IconButton(
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              onPressed: (dirty && !_saving) ? _save : null,
              tooltip: tr('Simpan'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _generatePdf,
            tooltip: tr('Preview PDF'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: showCustomLocation
                            ? _customLocationValue
                            : (currentLocation.isEmpty ? null : currentLocation),
                        decoration: InputDecoration(
                          labelText: tr('Lokasi Umum'),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          ...locationNames.map(
                            (name) => DropdownMenuItem<String>(
                              value: name,
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DropdownMenuItem<String>(
                            value: _customLocationValue,
                            child: Text(tr('Lainnya...')),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            if (value == _customLocationValue) {
                              _customLocation = true;
                              if (locationNames.contains(_locController.text.trim())) {
                                _locController.clear();
                              }
                            } else {
                              _customLocation = false;
                              _locController.text = value;
                              _markDirty();
                            }
                          });
                        },
                      ),
                      if (showCustomLocation)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: TextField(
                            controller: _locController,
                            decoration: InputDecoration(
                              labelText: tr('Lokasi baru (di luar master)'),
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (_) => _markDirty(),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  onPressed: _openLocationMaster,
                  icon: const Icon(Icons.map_outlined),
                  tooltip: tr('Kelola Master Lokasi'),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: _selectMonth,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(_evidence.bulanLabel),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _evidence.points.length,
              itemBuilder: (ctx, i) => _buildPointCard(i),
            ),
          ),
        ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoomablePdfPreview extends StatefulWidget {
  final Future<Uint8List> Function(PdfPageFormat format) build;
  final Object? cacheKey;

  const _ZoomablePdfPreview({required this.build, this.cacheKey});

  @override
  State<_ZoomablePdfPreview> createState() => _ZoomablePdfPreviewState();
}

class _ZoomablePdfPreviewState extends State<_ZoomablePdfPreview> {
  final _controller = TransformationController();
  final _focusNode = FocusNode();
  MemoryImage? _pageImage;
  Size? _pageSize;
  Uint8List? _bytes;
  int _pageIndex = 0;
  int _pageCount = 0;
  int _rasterToken = 0;
  bool _loading = true;
  double _scale = 1;
  bool _ctrlHeld = false;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _prepare();
    _showControls();
  }

  @override
  void didUpdateWidget(covariant _ZoomablePdfPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey) {
      _rasterToken++;
      _pageImage = null;
      _loading = true;
      _prepare();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // Hitung halaman dari byte PDF. PDF hasil tanda tangan punya objek duplikat
  // (incremental update), jadi dedup berdasarkan nomor objek terdekat.
  int _countPages(Uint8List bytes) {
    final text = String.fromCharCodes(bytes);
    final objects = RegExp(r'(\d+)\s+0\s+obj');
    final ids = <String>{};
    for (final match in RegExp(r'/Type\s*/Page(?!s)').allMatches(text)) {
      final before = text.substring(0, match.start);
      final obj = objects.allMatches(before).lastOrNull;
      if (obj != null) ids.add(obj.group(1)!);
    }
    return ids.isEmpty
        ? RegExp(r'/Type\s*/Page(?!s)').allMatches(text).length
        : ids.length;
  }

  Future<void> _prepare() async {
    try {
      final bytes = await widget.build(PdfPageFormat.a4);
      _bytes = bytes;
      final count = _countPages(bytes);
      if (!mounted) return;
      setState(() => _pageCount = count > 0 ? count : 1);
      await _rasterPage();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _rasterPage() async {
    final bytes = _bytes;
    if (bytes == null) return;
    final token = ++_rasterToken;
    if (mounted) setState(() => _loading = true);
    try {
      await for (final page in Printing.raster(
        bytes,
        // Printing.raster memakai indeks 0-based (README: [0, 1] = halaman 1-2).
        pages: [_pageIndex],
        dpi: 120,
      )) {
        final png = await page.toPng();
        if (token != _rasterToken || !mounted) return;
        setState(() {
          _pageImage = MemoryImage(png);
          _pageSize = Size(page.width.toDouble(), page.height.toDouble());
          _loading = false;
        });
        return;
      }
      if (token == _rasterToken && mounted) setState(() => _loading = false);
    } catch (_) {
      if (token == _rasterToken && mounted) setState(() => _loading = false);
    }
  }

  void _goToPage(int index) {
    if (_pageCount <= 0) return;
    final next = index < 0 ? 0 : (index >= _pageCount ? _pageCount - 1 : index);
    if (next == _pageIndex) return;
    _showControls();
    setState(() {
      _pageIndex = next;
      _controller.value = Matrix4.identity();
      _scale = 1;
      _pageImage = null;
    });
    _rasterPage();
  }

  void _handleHorizontalDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 200) return;
    _goToPage(_pageIndex + (velocity < 0 ? 1 : -1));
  }

  void _showControls() {
    if (!mounted) return;
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  void _setCtrl(bool value) {
    if (value == _ctrlHeld) return;
    if (mounted) setState(() => _ctrlHeld = value);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final isCtrl = event.logicalKey == LogicalKeyboardKey.controlLeft ||
        event.logicalKey == LogicalKeyboardKey.controlRight;
    if (isCtrl) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        _setCtrl(true);
      } else if (event is KeyUpEvent) {
        _setCtrl(false);
      }
    }
    return KeyEventResult.ignored;
  }

  // focal == null → zoom dari tengah kertas (tombol/slider).
  // focal != null → zoom dari titik kursor (wheel/pinch).
  void _applyScaleAt(double value, Offset? focal) {
    _showControls();
    final next = value.clamp(1.0, 5.0).toDouble();
    final old = _controller.value.getMaxScaleOnAxis();
    if (old <= 0) return;
    final factor = next / old;
    if ((factor - 1).abs() < 0.0001) return;
    final point = focal ??
        (context.findRenderObject() as RenderBox?)?.size.center(Offset.zero) ??
            Offset.zero;
    _controller.value = Matrix4.identity()
      ..multiply(Matrix4.translationValues(point.dx, point.dy, 0))
      ..multiply(Matrix4.diagonal3Values(factor, factor, 1))
      ..multiply(Matrix4.translationValues(-point.dx, -point.dy, 0))
      ..multiply(_controller.value);
    if ((next - _scale).abs() > 0.001 && mounted) {
      setState(() => _scale = next);
    }
  }

  void _zoomCenter(double factor) => _applyScaleAt(_scale * factor, null);

  void _handleSignal(PointerSignalEvent signal) {
    if (signal is! PointerScrollEvent) return;
    if (!_ctrlHeld || signal.scrollDelta.dy == 0) return;
    _applyScaleAt(
      _scale * (signal.scrollDelta.dy < 0 ? 1.12 : 1 / 1.12),
      signal.localPosition,
    );
  }

  // Menyerupai PdfPreviewPage bawaan printing: kertas putih, shadow tipis,
  // margin simetris, dan rasio halaman dijaga lewat AspectRatio.
  Widget _paper() {
    final raster = _pageSize;
    final aspectRatio = raster == null || raster.height <= 0
        ? _pdfPageW / _pdfPageH
        : raster.width / raster.height;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Container(
          margin: const EdgeInsets.only(
            left: 20,
            top: 8,
            right: 20,
            bottom: 12,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: <BoxShadow>[
              BoxShadow(offset: Offset(0, 3), blurRadius: 5),
            ],
          ),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: _pageImage == null
                ? const SizedBox()
                : Image(image: _pageImage!, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_pageCount == 0) {
      return Center(child: CircularProgressIndicator());
    }
    final colors = Theme.of(context).colorScheme;
    final pill = BoxDecoration(
      color: colors.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: colors.outlineVariant),
    );
    final labelStyle = TextStyle(fontSize: 11, color: colors.onSurface);

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      onFocusChange: (focused) {
        if (!focused) _setCtrl(false);
      },
      child: Listener(
        onPointerDown: (_) {
          _focusNode.requestFocus();
          _showControls();
        },
        onPointerSignal: _handleSignal,
        child: RepaintBoundary(
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: Color(0xFFD9DDE3)),
              ),
              ClipRect(
                child: IgnorePointer(
                  child: SizedBox.expand(
                    child: Opacity(
                      opacity: 0.16,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/images/dynaispace-logo-mark.png',
                              width: 2200,
                              height: 2200,
                              fit: BoxFit.contain,
                              errorBuilder: (ctx, err, st) => const SizedBox.shrink(),
                            ),
                            Text(tr('DynaiSpace'),
                              style: const TextStyle(
                                fontSize: 80,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: _handleHorizontalDrag,
                onDoubleTap: () => _applyScaleAt(1, null),
                child: Container(
                  color: Colors.transparent,
                  child: InteractiveViewer(
                    transformationController: _controller,
                    minScale: 1,
                    maxScale: 5,
                    scaleFactor: 1000000000,
                    panEnabled: _scale > 1,
                    onInteractionEnd: (_) {
                      final current = _controller.value.getMaxScaleOnAxis();
                      if ((current - _scale).abs() > 0.01 && mounted) {
                        setState(() => _scale = current);
                      }
                    },
                    child: _paper(),
                  ),
                ),
              ),
              if (_loading)
                Center(child: CircularProgressIndicator()),
              Positioned(
                top: 12,
                left: 0,
                right: 0,
                child: MouseRegion(
                  onEnter: (_) => _showControls(),
                  child: Visibility(
                    visible: _controlsVisible,
                    maintainState: true,
                    child: Center(
                        child: Container(
                          decoration: pill,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => _zoomCenter(1 / 1.2),
                                icon: const Icon(Icons.zoom_out, size: 18),
                                tooltip: tr('Perkecil'),
                              ),
                              Text(
                                '${(_scale * 100).round()}%',
                                style: labelStyle,
                              ),
                              SizedBox(
                                width: 220,
                                child: Slider(
                                  value: _scale,
                                  min: 1,
                                  max: 5,
                                  onChanged: (v) => _applyScaleAt(v, null),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _zoomCenter(1.2),
                                icon: const Icon(Icons.zoom_in, size: 18),
                                tooltip: tr('Perbesar'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: MouseRegion(
                  onEnter: (_) => _showControls(),
                  child: Visibility(
                    visible: _controlsVisible,
                    maintainState: true,
                    child: Center(
                        child: Container(
                          decoration: pill,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: _pageIndex > 0
                                    ? () => _goToPage(0)
                                    : null,
                                icon: const Icon(Icons.first_page, size: 18),
                                tooltip: tr('Halaman pertama'),
                              ),
                              IconButton(
                                onPressed: _pageIndex > 0
                                    ? () => _goToPage(_pageIndex - 1)
                                    : null,
                                icon: const Icon(Icons.chevron_left, size: 18),
                                tooltip: tr('Halaman sebelumnya'),
                              ),
                              Text(
                                '${_pageIndex + 1} / $_pageCount',
                                style: labelStyle,
                              ),
                              IconButton(
                                onPressed: _pageIndex < _pageCount - 1
                                    ? () => _goToPage(_pageIndex + 1)
                                    : null,
                                icon: const Icon(Icons.chevron_right, size: 18),
                                tooltip: tr('Halaman berikutnya'),
                              ),
                              IconButton(
                                onPressed: _pageIndex < _pageCount - 1
                                    ? () => _goToPage(_pageCount - 1)
                                    : null,
                                icon: const Icon(Icons.last_page, size: 18),
                                tooltip: tr('Halaman terakhir'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SlaPdfPage extends StatefulWidget {
  final SlaEvidence data;
  const SlaPdfPage({required this.data, super.key});

  @override
  State<SlaPdfPage> createState() => _SlaPdfPageState();
}

class _SlaPdfBlock {
  final int index;
  final List<Uint8List> photos;
  final bool noActivity;

  const _SlaPdfBlock(this.index, {this.photos = const [], this.noActivity = false});
}

class _SlaPdfPageState extends State<SlaPdfPage> {
  static pw.Font? _carlitoBold;
  Uint8List? _pdfBytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _renderPdf();
  }

  Future<void> _renderPdf() async {
    final pdf = pw.Document();
    _carlitoBold ??= await PdfGoogleFonts.carlitoBold();
    final bold = _carlitoBold!;

    final points = widget.data.points;
    final photosByPoint = <List<Uint8List>>[];
    for (final p in points) {
      final bytes = <Uint8List>[];
      if (!p.noActivity && p.fotos.isNotEmpty) {
        for (final hash in p.fotos) {
          final data = await ImageStorage.loadImage(hash);
          // Foto tidak valid hanya dilewati saat render. Data user tidak
          // diubah atau dihapus hanya karena membuka PDF.
          if (isValidImageBytes(data)) bytes.add(data);
        }
      }
      photosByPoint.add(bytes);
    }

    // Susun halaman:
    // - Point berfoto → halaman sendiri (6 foto/halaman, header diulang).
    // - Point noActivity berurutan (bertetangga) → tumpuk 1 halaman, header
    //   diskalakan agar muat, satu label TIDAK ADA KEGIATAN.
    // - Point kosong tanpa centang → 1 halaman sendiri, header normal, tanpa
    //   label. Tidak pernah digabung dengan point lain.
    final pages = <List<_SlaPdfBlock>>[];
    var noActivityRun = <_SlaPdfBlock>[];

    void flushNoActivityRun() {
      if (noActivityRun.isNotEmpty) {
        pages.add(List<_SlaPdfBlock>.from(noActivityRun));
        noActivityRun = <_SlaPdfBlock>[];
      }
    }

    for (var i = 0; i < points.length; i++) {
      final photos = photosByPoint[i];
      if (photos.isNotEmpty) {
        flushNoActivityRun();
        for (var start = 0; start < photos.length; start += 6) {
          final end = start + 6 > photos.length ? photos.length : start + 6;
          pages.add([_SlaPdfBlock(i, photos: photos.sublist(start, end))]);
        }
      } else if (points[i].noActivity) {
        // noActivity bertetangga → kumpulkan dalam satu run
        noActivityRun.add(_SlaPdfBlock(i, noActivity: true));
      } else {
        // Kosong tanpa centang → halaman sendiri, putus run noActivity
        flushNoActivityRun();
        pages.add([_SlaPdfBlock(i)]);
      }
    }
    flushNoActivityRun();

    final title = 'EVIDENCE SLA BULAN ${widget.data.bulanLabel.toUpperCase()}';
    final lokasi = 'LOKASI ${widget.data.lokasi.toUpperCase()}';

    pw.Widget headerLine(String text, {double height = 31.7, double fontSize = 18}) => pw.SizedBox(
          height: height,
          child: pw.Center(
            child: pw.Text(text, style: pw.TextStyle(font: bold, fontSize: fontSize)),
          ),
        );

    for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final blocks = pages[pageIndex];
      // Halaman noActivity run: semua blok punya noActivity == true dan > 1 blok
      // atau 1 blok yang memang noActivity.
      final isNoActivityPage = blocks.every((b) => b.noActivity);
      final blockCount = blocks.length;

      // Skala header untuk halaman noActivity agar muat 1 halaman.
      // A4 tinggi 842 pt, margin 36×2 = 72, sisa 770. Label butuh ~40 pt.
      // Tiap blok butuh 2 baris (POINT + LOKASI) + opsional judul di blok pertama.
      final totalLines = blockCount * 2 + (pageIndex == 0 ? 1 : 0);
      final availHeight = 770.0 - (isNoActivityPage ? 40 : 0);
      final lineH = totalLines > 0 ? (availHeight / totalLines).clamp(14.0, 31.7) : 31.7;
      final fSize = (lineH / 31.7 * 18).clamp(8.0, 18.0);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(0),
          build: (pw.Context context) {
            final children = <pw.Widget>[];
            for (var blockIndex = 0; blockIndex < blocks.length; blockIndex++) {
              final block = blocks[blockIndex];
              final showTitle = pageIndex == 0 && blockIndex == 0;
              children.add(
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    if (showTitle) headerLine(title, height: lineH, fontSize: fSize),
                    headerLine('POINT ${block.index + 1} : ${points[block.index].judul}', height: lineH, fontSize: fSize),
                    headerLine(lokasi, height: lineH, fontSize: fSize),
                  ],
                ),
              );
              if (block.photos.isNotEmpty) {
                children.add(pw.SizedBox(height: 10));
                children.add(buildSlaPhotoGridWidget(block.photos));
              }
            }
            if (isNoActivityPage) {
              children.add(
                pw.Expanded(
                  child: pw.Center(
                    child: pw.Text(
                      'TIDAK ADA KEGIATAN',
                      style: pw.TextStyle(
                        font: bold,
                        fontSize: 18,
                        color: PdfColor.fromHex('#5B9BD5'),
                      ),
                    ),
                  ),
                ),
              );
            }
            return pw.Padding(
              padding: const pw.EdgeInsets.all(36),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: children,
              ),
            );
          },
        ),
      );
    }

    final bytes = await pdf.save();
    if (mounted) setState(() => _pdfBytes = bytes);
  }

  Future<void> _savePdf() async {
    if (_saving || _pdfBytes == null) return;
    setState(() => _saving = true);
    try {
      await _savePdfInner();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePdfInner() async {
    final baseName = 'EVIDENCE SLA BULAN ${widget.data.bulanLabel.toUpperCase()}';
    final suggestedName = '$baseName.pdf';
    final result = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan PDF',
      fileName: suggestedName,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      bytes: _pdfBytes!,
    );
    if (result == null) return;

    var savedPath = result;
    var savedName = p.basename(result);
    if (File(result).existsSync() &&
        p.extension(result).toLowerCase() != '.pdf') {
      final dir = p.dirname(result);
      final stem = p.basenameWithoutExtension(result);
      var target = p.join(dir, '$stem.pdf');
      var counter = 2;
      while (File(target).existsSync()) {
        target = p.join(dir, '$stem $counter.pdf');
        counter++;
      }
      await File(result).rename(target);
      savedPath = target;
      savedName = p.basename(target);
    }

    if (!mounted) return;
    final canOpen = File(savedPath).existsSync();
    final store = StoreScope.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${tr('PDF tersimpan')}: $savedName'),
        duration: const Duration(seconds: 4),
        persist: false,
        action: canOpen
            ? SnackBarAction(
                label: tr('Buka'),
                onPressed: () =>
                    store.runBusy(() => openFileWithOs(savedPath)),
              )
            : SnackBarAction(
                label: tr('Tutup'),
                onPressed: () =>
                    ScaffoldMessenger.of(context).hideCurrentSnackBar(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MacScaffold(
      selected: 'Evidence SLA Bulanan',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: tr('Preview PDF Evidence SLA'),
      actions: [
        IconButton(
          onPressed: _pdfBytes == null
              ? null
              : () => printPdfBytes(
                    context,
                    _pdfBytes!,
                    'EVIDENCE SLA BULAN ${widget.data.bulanLabel.toUpperCase()}',
                  ),
          icon: const Icon(Icons.print, size: 18),
          tooltip: tr('Print PDF'),
        ),
        IconButton(
          onPressed: _pdfBytes == null
              ? null
              : () => sharePdfBytes(
                    _pdfBytes!,
                    'EVIDENCE SLA BULAN ${widget.data.bulanLabel.toUpperCase()}',
                  ),
          icon: const Icon(Icons.share, size: 18),
          tooltip: tr('Bagikan PDF'),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: (_pdfBytes != null && !_saving) ? _savePdf : null,
          icon: _saving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_alt, size: 16),
          label: Text(_saving ? 'Menyimpan...' : 'Simpan PDF'),
        ),
        const SizedBox(width: 16),
      ],
      body: _pdfBytes == null
          ? Center(child: CircularProgressIndicator())
          : _ZoomablePdfPreview(
              build: (_) async => _pdfBytes!,
            ),
    );
  }
}
