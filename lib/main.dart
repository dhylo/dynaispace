import 'dart:convert';
import 'package:crypto/crypto.dart';

import 'package:flutter/gestures.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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

import 'package:qr_flutter/qr_flutter.dart';

import 'ui/mac_theme.dart';
import 'ui/mac_widgets.dart';
import 'signing.dart';

const navy = Color(0xFF12345B);
const blue = Color(0xFF1D70B8);

const _pdfSigSlotW = 225.0;
const _pdfSigSlotH = 102.0;
// Fixed name position inside signature slot. Signature moves above it.
const _sigNameTop = 90.0;
const _sigFooterH = 140.0;

const _pdfPageW = 595.28;
const _pdfPagePadLeft = 42.0;
const _pdfPagePadTop = 35.0;
const _pdfPagePadRight = 42.0;
const _pdfContentW = _pdfPageW - _pdfPagePadLeft - _pdfPagePadRight;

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




final dates = DateFormat('dd/MM/yyyy');
final fullDates = DateFormat('EEEE, dd MMMM yyyy', 'id_ID');

// Helper sanitasi teks
String _clean(String? input) =>
    (input ?? '').replaceAll(RegExp(r'[\r\n\t]+'), ' ').trim().replaceAll(RegExp(r'\s+'), ' ');

String _cleanMultiline(String? input) =>
    (input ?? '').replaceAll('\r', '').trim();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  final prefs = await SharedPreferences.getInstance();
  final store = AppStore(prefs);
  await store.load();

  // Load logo
  try {
    final byteData = await rootBundle.load('assets/images/logo_tamesti.png');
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

class App extends StatelessWidget {
  final AppStore store;
  const App({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => MacThemeScope(
        mode: store.themeMode,
        onChanged: store.setThemeMode,
        child: StoreScope(
          store: store,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Inspeksi & Monitoring',
            scrollBehavior: const _MacScrollBehavior(),
            theme: macLightTheme(),
            darkTheme: macDarkTheme(),
            themeMode: store.themeMode,
            home: const HomePage(),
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
  } else if (value == 'Pengaturan Master') {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MasterPage()),
      (route) => route.isFirst,
    );
  } else if (value == 'Verifikasi Dokumen') {
    showVerificationDialog(context);
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  }
}

class Unit {
  String id;
  String name;
  String code;
  Unit({required this.id, required String name, String code = ''})
    : name = _clean(name),
      code = _clean(code);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'code': code};
  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      id: json['id'] as String,
      name: json['name'] as String,
      code: (json['code'] ?? '') as String,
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
  String unitId;
  List<Finding> findings;
  String notes;
  String? picSignerId;
  String? signature;
  String compositeImage;
  double? sigX;
  double? sigY;
  double? sigW;
  bool sigAbsolute;
  bool signatureCropped;
  bool sigPosV2;
  int sigLayoutVersion;
  bool showSignature;

  Inspection({
    required this.id,
    required this.date,
    required this.unitId,
    required this.findings,
    String notes = '',
    this.picSignerId,
    this.signature,
    this.compositeImage = '',
    this.sigX,
    this.sigY,
    this.sigW,
    this.sigAbsolute = false,
    this.signatureCropped = false,
    this.sigPosV2 = false,
    this.sigLayoutVersion = 0,
    this.showSignature = true,
  }) : notes = _cleanMultiline(notes);

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'unitId': unitId,
    'findings': findings.map((item) => item.toJson()).toList(),
    'notes': notes,
    'picSignerId': picSignerId,
    'signature': signature,
    'compositeImage': compositeImage,
    'sigX': sigX,
    'sigY': sigY,
    'sigW': sigW,
    'sigAbsolute': sigAbsolute,
    'signatureCropped': signatureCropped,
    'sigPosV2': sigPosV2,
    'sigLayoutVersion': sigLayoutVersion,
    'showSignature': showSignature,
  };

  factory Inspection.fromJson(Map<String, dynamic> json) {
    final rawFindings = (json['findings'] as List<dynamic>? ?? []);
    return Inspection(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      unitId: json['unitId'] as String,
      findings: rawFindings
          .map((item) => Finding.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      notes: (json['notes'] ?? '') as String,
      picSignerId: json['picSignerId'] as String?,
      signature: json['signature'] as String?,
      compositeImage: (json['compositeImage'] ?? '') as String,
      sigX: json['sigX'] as double?,
      sigY: json['sigY'] as double?,
      sigW: json['sigW'] as double?,
      sigAbsolute: json['sigAbsolute'] as bool? ?? false,
      signatureCropped: json['signatureCropped'] as bool? ?? false,
      sigPosV2: json['sigPosV2'] as bool? ?? false,
      sigLayoutVersion: json['sigLayoutVersion'] as int? ?? 0,
      showSignature: json['showSignature'] as bool? ?? true,
    );
  }
}

class AppStore extends ChangeNotifier {
  final SharedPreferences prefs;
  AppSigner? signer;
  Uint8List? logoBytes;
  List<Unit> units = [];
  List<Staff> staff = [];
  List<Inspection> inspections = [];
  String companyName = 'PT. TAMESTI PALIKSSA SEJAHTERA';
  ThemeMode themeMode = ThemeMode.system;

  AppStore(this.prefs);

  Future<void> load() async {
    final unitData = prefs.getString('units');
    final staffData = prefs.getString('staff');
    final inspectionData = prefs.getString('inspections');

    if (unitData != null) {
      units = (jsonDecode(unitData) as List<dynamic>)
          .map((item) => Unit.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (staffData != null) {
      staff = (jsonDecode(staffData) as List<dynamic>)
          .map((item) => Staff.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    if (inspectionData != null) {
      inspections = (jsonDecode(inspectionData) as List<dynamic>)
          .map((item) => Inspection.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    companyName = prefs.getString('companyName') ?? companyName;
    themeMode = switch (prefs.getString('themeMode')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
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

  Staff? findStaff(String? id) {
    if (id == null) return null;
    for (final item in staff) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> saveAll() async {
    await prefs.setString(
      'units',
      jsonEncode(units.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'staff',
      jsonEncode(staff.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      'inspections',
      jsonEncode(inspections.map((e) => e.toJson()).toList()),
    );
    await prefs.setString('companyName', companyName);
    notifyListeners();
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

  Future<void> saveInspection(Inspection value) async {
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final menus = <_MenuItem>[
      _MenuItem('Inspeksi Bulanan', Icons.fact_check, true, () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const InspectionListPage()),
        );
      }),
      _MenuItem(
        'Monitoring Kesehatan Bulanan',
        Icons.health_and_safety,
        false,
        null,
      ),
      _MenuItem('Evidence SLA Bulanan', Icons.photo_library, false, null),
      _MenuItem('Evaluasi Bulanan', Icons.assessment, false, null),
      _MenuItem('Pengaturan Master', Icons.settings, true, () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MasterPage()),
        );
      }),
    ];

    return Scaffold(
      body: MacShell(
        selected: 'Beranda',
        onSelected: (value) => _navigateMacMenu(context, value),
        title: 'Beranda',
        subtitle: 'Inspeksi & Monitoring',
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 950),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Beranda',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('Pilih menu untuk mulai bekerja.'),
                  const SizedBox(height: 28),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 330,
                            mainAxisExtent: 150,
                            crossAxisSpacing: 18,
                            mainAxisSpacing: 18,
                          ),
                      itemCount: menus.length,
                      itemBuilder: (context, index) {
                        final menu = menus[index];
                        return Card(
                          elevation: menu.enabled ? 2 : 0,
                          color: menu.enabled
                              ? Colors.white
                              : Colors.grey.shade200,
                          child: InkWell(
                            onTap: menu.enabled ? menu.action : null,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Icon(
                                    menu.icon,
                                    size: 40,
                                    color: menu.enabled ? blue : Colors.grey,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      menu.title,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: menu.enabled
                                            ? navy
                                            : Colors.grey,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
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

class _MenuItem {
  final String title;
  final IconData icon;
  final bool enabled;
  final VoidCallback? action;
  _MenuItem(this.title, this.icon, this.enabled, this.action);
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
              title: 'Master Data',
              child: Column(
                children: [
                  MasterTile('Master Unit', Icons.business, () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UnitPage()),
                    );
                  }),
                  const Divider(),
                  MasterTile('Master Staff / PIC', Icons.people, () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StaffPage()),
                    );
                  }),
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
  final VoidCallback onTap;
  const MasterTile(this.title, this.icon, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 18),
      title: Text(title, style: const TextStyle(fontSize: 13)),
      trailing: const Icon(Icons.chevron_right, size: 14),
      onTap: onTap,
    );
  }
}

class UnitPage extends StatelessWidget {
  const UnitPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MacScaffold(
      selected: 'Pengaturan Master',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: 'Master Unit',
      actions: [
        FilledButton.icon(
          onPressed: () => editUnit(context),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Tambah'),
        ),
        const SizedBox(width: 8),
      ],
      body: store.units.isEmpty
          ? const EmptyState('Belum ada unit.')
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: store.units.length,
              itemBuilder: (context, index) {
                final unit = store.units[index];
                return Card(
                  child: ListTile(
                    title: Text(unit.name),
                    subtitle: Text(
                      unit.code.isEmpty ? 'Tanpa kode' : 'Kode: ${unit.code}',
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          onPressed: () => editUnit(context, value: unit),
                          icon: const Icon(Icons.edit),
                        ),
                        IconButton(
                          onPressed: () => deleteConfirm(
                            context,
                            'unit ini',
                            () => store.deleteUnit(unit.id),
                          ),
                          icon: const Icon(Icons.delete, color: Colors.red),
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

Future<void> editUnit(BuildContext context, {Unit? value}) async {
  final name = TextEditingController(text: value?.name ?? '');
  final code = TextEditingController(text: value?.code ?? '');

  final result = await showDialog<Unit>(
    context: context,
    builder: (ctx) => _UnitDialog(name: name, code: code, value: value),
  );

  if (result != null && context.mounted) {
    await StoreScope.of(context).saveUnit(result);
  }
}

class _UnitDialog extends StatefulWidget {
  final TextEditingController name;
  final TextEditingController code;
  final Unit? value;

  const _UnitDialog({required this.name, required this.code, this.value});

  @override
  State<_UnitDialog> createState() => _UnitDialogState();
}

class _UnitDialogState extends State<_UnitDialog> {
  @override
  void dispose() {
    widget.name.dispose();
    widget.code.dispose();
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
              decoration: const InputDecoration(labelText: 'Nama unit'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.code,
              decoration: const InputDecoration(labelText: 'Kode unit'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (widget.name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Unit(
                id:
                    widget.value?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                name: widget.name.text.trim(),
                code: widget.code.text.trim(),
              ),
            );
          },
          child: const Text('Simpan'),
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
      title: 'Master Staff / PIC',
      actions: [
        FilledButton.icon(
          onPressed: () => editStaff(context),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Tambah'),
        ),
        const SizedBox(width: 8),
      ],
      body: store.staff.isEmpty
          ? const EmptyState('Belum ada staff / PIC.')
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: store.staff.length,
              itemBuilder: (context, index) {
                final person = store.staff[index];
                return Card(
                  child: ListTile(
                    title: Text(person.name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.position.isEmpty
                              ? 'Jabatan belum diisi'
                              : person.position,
                        ),
                        if (person.signature != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Container(
                              height: 24,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle, size: 12, color: Colors.green),
                                  SizedBox(width: 4),
                                  Text(
                                    'TTD Tersedia',
                                    style: TextStyle(fontSize: 10, color: Colors.green),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          onPressed: () => showStaffQr(context, person, store),
                          icon: const Icon(Icons.qr_code, color: blue),
                          tooltip: 'Tampilkan QR Verifikasi',
                        ),
                        IconButton(
                          onPressed: () => editStaff(context, value: person),
                          icon: const Icon(Icons.edit),
                        ),
                        IconButton(
                          onPressed: () => deleteConfirm(
                            context,
                            'staff ini',
                            () => store.deleteStaff(person.id),
                          ),
                          icon: const Icon(Icons.delete, color: Colors.red),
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
      title: const Text('Verifikasi TTD Digital'),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tempel teks dari hasil scan QR TTD untuk memverifikasi keaslian dokumen.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'Paste data QR di sini...',
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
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
            final isValid = appFingerprint != null && certFingerprint == appFingerprint;

            showDialog(
              context: context,
              builder: (ctx2) => AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      isValid ? Icons.check_circle : Icons.error,
                      color: isValid ? Colors.green : Colors.red,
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
                      const Text('Dokumen ini ditandatangani secara digital oleh aplikasi resmi.')
                    else
                      const Text('Peringatan: Sertifikat penanda tangan tidak dikenali atau dokumen mungkin palsu.'),
                    const Divider(height: 24),
                    Text('Nama: ${data['Nama'] ?? '-'}'),
                    Text('Jabatan: ${data['Jabatan'] ?? '-'}'),
                    Text('Unit: ${data['Unit'] ?? '-'}'),
                    Text('Tanggal: ${data['Tanggal'] ?? '-'}'),
                    const SizedBox(height: 8),
                    Text(
                      'Hash TTD: ${data['SHA256'] ?? '-'}',
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  ],
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx2), child: const Text('OK')),
                ],
              ),
            );
          },
          child: const Text('Verifikasi'),
        ),
      ],
    ),
  );
  controller.dispose();
}

Future<void> showStaffQr(BuildContext context, Staff staff, AppStore store) async {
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
      final formattedHash = hash.replaceAllMapped(
        RegExp(r'.{4}'),
        (match) => '${match.group(0)} ',
      ).trim();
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
            const Text(
              'Scan QR ini untuk memverifikasi identitas penanda tangan.',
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
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teks verifikasi disalin')));
          },
          child: const Text('Salin Teks'),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
      ],
    ),
  );
}

Future<void> editStaff(BuildContext context, {Staff? value}) async {
  final name = TextEditingController(text: value?.name ?? '');
  final position = TextEditingController(text: value?.position ?? '');
  final result = await showDialog<Staff>(
    context: context,
    builder: (ctx) => _StaffDialog(name: name, position: position, value: value),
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
      title: Text(widget.value == null ? 'Tambah Staff / PIC' : 'Edit Staff / PIC'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nama staff / PIC'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.position,
              decoration: const InputDecoration(labelText: 'Jabatan'),
            ),
            const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Tanda Tangan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Image.memory(base64Decode(signature!), fit: BoxFit.contain),
                  ),
                OutlinedButton.icon(
                  onPressed: pickSignature,
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('Upload'),
                ),
                if (signature != null)
                  IconButton(
                    onPressed: () => setState(() => signature = null),
                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (widget.name.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Staff(
                id: widget.value?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                name: widget.name.text.trim(),
                position: widget.position.text.trim(),
                signature: signature,
              ),
            );
          },
          child: const Text('Simpan'),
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
      title: 'Pengaturan Umum',
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nama perusahaan',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(controller: company),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () async {
                  await store.saveCompany(company.text);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Pengaturan tersimpan')),
                    );
                  }
                },
                icon: const Icon(Icons.save),
                label: const Text('Simpan'),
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
  String query = '';

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final lower = query.toLowerCase();
    final list = store.inspections.where((item) {
      final unit = store.findUnit(item.unitId)?.name.toLowerCase() ?? '';
      return unit.contains(lower) || dates.format(item.date).contains(query);
    }).toList();

    void addInspection() {
      if (store.units.isEmpty) {
        showInfo(context, 'Tambah unit terlebih dahulu di Pengaturan Master.');
        return;
      }
      final inspection = Inspection(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: DateTime.now(),
        unitId: store.units.first.id,
        findings: [Finding()],
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InspectionFormPage(data: inspection)),
      );
    }

    return MacScaffold(
      selected: 'Inspeksi Bulanan',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: 'Inspeksi Bulanan',
      actions: [
        FilledButton.icon(
          onPressed: addInspection,
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Tambah'),
        ),
        const SizedBox(width: 8),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 17),
                  hintText: 'Cari tanggal atau unit',
                ),
                onChanged: (value) => setState(() => query = value),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState('Belum ada data inspeksi.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final item = list[index];
                      return Card(
                        child: ListTile(
                          title: Text(
                            store.findUnit(item.unitId)?.name ?? 'Unit dihapus',
                          ),
                          subtitle: Text(
                            '${dates.format(item.date)} • ${item.findings.length} temuan',
                          ),
                          trailing: Wrap(
                            children: [
                              IconButton(
                                tooltip: 'PDF',
                                onPressed: () => openPdf(context, item),
                                icon: const Icon(
                                  Icons.picture_as_pdf,
                                  color: Colors.red,
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        InspectionFormPage(data: item),
                                  ),
                                ),
                                icon: const Icon(Icons.edit),
                              ),
                              IconButton(
                                onPressed: () => deleteConfirm(
                                  context,
                                  'inspeksi ini',
                                  () => store.deleteInspection(item.id),
                                ),
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                              ),
                            ],
                          ),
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

class InspectionFormPage extends StatefulWidget {
  final Inspection data;
  const InspectionFormPage({super.key, required this.data});
  @override
  State<InspectionFormPage> createState() => _InspectionFormPageState();
}

class _InspectionFormPageState extends State<InspectionFormPage> {
  late Inspection data;
  late TextEditingController notes;
  String? selectedSignerId;

  @override
  void initState() {
    super.initState();
    data = widget.data;
    notes = TextEditingController(text: data.notes);
    selectedSignerId = data.picSignerId;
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

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return MacScaffold(
      selected: 'Inspeksi Bulanan',
      onSelected: (value) => _navigateMacMenu(context, value),
      title: 'Inspeksi Bulanan',
      subtitle: 'Halaman 1 · Data & Temuan',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 950),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Data Inspeksi',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                MacCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: chooseDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Hari / Tanggal',
                            ),
                            child: Text(dates.format(data.date)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: data.unitId.isEmpty
                              ? null
                              : data.unitId,
                          decoration: const InputDecoration(
                            labelText: 'Inspeksi BUJP ke Unit',
                          ),
                          items: store.units
                              .map(
                                (unit) => DropdownMenuItem(
                                  value: unit.id,
                                  child: Text(
                                    unit.code.isEmpty
                                        ? unit.name
                                        : '${unit.name} (${unit.code})',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => data.unitId = value ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Temuan (maksimal 5)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: data.findings.length >= 5
                          ? null
                          : () => setState(() => data.findings.add(Finding())),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah baris'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...data.findings.asMap().entries.map(
                  (entry) => FindingEditor(
                    index: entry.key,
                    finding: entry.value,
                    staff: store.staff,
                    onChanged: () => setState(() {}),
                    onRemove: data.findings.length > 1
                        ? () =>
                              setState(() => data.findings.removeAt(entry.key))
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: notes,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Temuan',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: selectedSignerId,
                        decoration: const InputDecoration(
                          labelText: 'Nama TTD (PIC)',
                        ),
                        selectedItemBuilder: (ctx) => store.staff
                            .map(
                              (p) => Text(
                                '${p.name} - ${p.position.isEmpty ? '-' : p.position}',
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            )
                            .toList(),
                        items: store.staff
                            .map(
                              (person) => DropdownMenuItem(
                                value: person.id,
                                child: Text(
                                  '${person.name} - ${person.position.isEmpty ? '-' : person.position}',
                                  overflow: TextOverflow.ellipsis,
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
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tanda Tangan Digital',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                (store.findStaff(selectedSignerId)?.signature !=
                                            null ||
                                        data.signature != null)
                                    ? Icons.check_circle
                                    : Icons.info_outline,
                                size: 16,
                                color: (store
                                                .findStaff(selectedSignerId)
                                                ?.signature !=
                                            null ||
                                        data.signature != null)
                                    ? Colors.green
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  (store
                                                  .findStaff(selectedSignerId)
                                                  ?.signature !=
                                              null ||
                                          data.signature != null)
                                      ? 'Tanda Tangan tersedia'
                                      : 'PIC ini belum memiliki Tanda Tangan. Atur di Master Staff.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: (store
                                                    .findStaff(selectedSignerId)
                                                    ?.signature !=
                                                null ||
                                            data.signature != null)
                                        ? Colors.green
                                        : Colors.grey,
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
                const SizedBox(height: 28),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () async {
                      if (data.unitId.isEmpty) {
                        showInfo(context, 'Pilih unit terlebih dahulu.');
                        return;
                      }
                      data.notes = notes.text;
                      data.picSignerId = selectedSignerId;
                      await store.saveInspection(data);
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DocumentationPage(data: data),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Simpan & Lanjut ke Dokumentasi'),
                  ),
                ),
              ],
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
  final List<Staff> staff;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const FindingEditor({
    super.key,
    required this.index,
    required this.finding,
    required this.staff,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  '${index + 1}.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: TextFormField(
                initialValue: finding.text,
                maxLines: 2,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(labelText: 'Temuan'),
                onChanged: (value) {
                  finding.text = value;
                  onChanged();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: staff.any((person) => person.id == finding.picId)
                    ? finding.picId
                    : null,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(labelText: 'PIC'),
                selectedItemBuilder: (ctx) => staff
                    .map(
                      (p) => Text(
                        p.name,
                        style: const TextStyle(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    )
                    .toList(),
                items: staff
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
                onChanged: (value) {
                  finding.picId = value;
                  onChanged();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: InkWell(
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
                  decoration: const InputDecoration(labelText: 'Target'),
                  child: Text(
                    finding.target == null
                        ? 'Pilih'
                        : dates.format(finding.target!),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(
                Icons.delete_outline,
                size: 18,
                color: Colors.red,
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
  List<String> images = [];

  bool _isDragging = false;

  Future<void> _addImageBytes(Uint8List bytes) async {
    if (images.length >= 9) return;
    setState(() {
      images.add(base64Encode(bytes));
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
    data = widget.data;
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final unit = store.findUnit(data.unitId)?.name ?? '-';
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyV, control: true):
            _pasteImage,
        const SingleActivator(LogicalKeyboardKey.keyV, meta: true): _pasteImage,
      },
      child: Focus(
        autofocus: true,
        child: MacScaffold(
          selected: 'Inspeksi Bulanan',
          onSelected: (value) => _navigateMacMenu(context, value),
          title: 'Dokumentasi',
          subtitle: 'Halaman 2 · Evidence',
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
                        Text('Hari / Tanggal: ${dates.format(data.date)}'),
                        Text('Inspeksi BUJP ke Unit: $unit'),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Gambar ${images.length}/9 (Drag-drop / Ctrl+V)',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  onPressed: images.length >= 9
                                      ? null
                                      : _pasteImage,
                                  icon: const Icon(Icons.content_paste),
                                  label: const Text('Paste'),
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
                                          final files = result.files
                                              .where((f) => f.bytes != null)
                                              .map(
                                                (f) => XFile.fromData(f.bytes!),
                                              )
                                              .toList();
                                          await _addFiles(files);
                                        },
                                  icon: const Icon(Icons.add_photo_alternate),
                                  label: const Text('Upload Gambar'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (images.isEmpty)
                          const EmptyState(
                            'Drop gambar di sini atau paste (Ctrl+V)',
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 260,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 1.25,
                                ),
                            itemCount: images.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: Image.memory(
                                      base64Decode(images[index]),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: CircleAvatar(
                                      backgroundColor: Colors.white,
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        onPressed: () => setState(
                                          () => images.removeAt(index),
                                        ),
                                        icon: const Icon(
                                          Icons.close,
                                          color: Colors.red,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        const SizedBox(height: 28),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            spacing: 12,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  data.compositeImage =
                                      await combineImagesToGrid(images);
                                  if (context.mounted) openPdf(context, data);
                                },
                                icon: const Icon(Icons.picture_as_pdf),
                                label: const Text('Preview PDF'),
                              ),
                              FilledButton.icon(
                                onPressed: () async {
                                  data.compositeImage =
                                      await combineImagesToGrid(images);
                                  await store.saveInspection(data);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Inspeksi tersimpan'),
                                      ),
                                    );
                                    Navigator.popUntil(
                                      context,
                                      (route) => route.isFirst,
                                    );
                                  }
                                },
                                icon: const Icon(Icons.save),
                                label: const Text('Simpan Inspeksi'),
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
      title: const Text('Konfirmasi'),
      content: Text('Hapus $label?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (result == true) await action();
}

void showInfo(BuildContext context, String text) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}

Future<String> combineImagesToGrid(List<String> base64Images) async {
  if (base64Images.isEmpty) return '';

  final decodedImages = base64Images
      .map((b64) {
        try {
          final bytes = base64Decode(b64);
          return img.decodeImage(bytes);
        } catch (_) {
          return null;
        }
      })
      .whereType<img.Image>()
      .toList();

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
    const canvasWidth = 1220;
    const horizontalMargin = 10;
    final resized = fitInside(
      decodedImages[0],
      canvasWidth - horizontalMargin * 2,
      1400,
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
  final int gridGap = isThreeCol ? 8 : 10;
  final int cellWidth = isThreeCol ? 400 : 500;
  final int cellHeight = isThreeCol ? 300 : 350;
  final int rows = (totalImages + cols - 1) ~/ cols;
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
      final formattedHash = hash.replaceAllMapped(
        RegExp(r'.{4}'),
        (match) => '${match.group(0)} ',
      ).trim();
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
  final sigTop = sigSlotTop + 2.0; // QR naik 6 pt, jarak atas/bawah seimbang

  pw.Widget renderQr() {
    return pw.Stack(
      alignment: pw.Alignment.center,
      children: [
        pw.SizedBox(
          width: qrSize,
          height: qrSize,
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high),
            data: qrPayload,
            drawText: false,
          ),
        ),
        if (store.logoBytes != null)
          pw.Container(
            width: qrSize * 0.22,
            height: qrSize * 0.22,
            decoration: const pw.BoxDecoration(
              color: PdfColors.white,
            ),
            padding: const pw.EdgeInsets.all(1),
            child: pw.Image(pw.MemoryImage(store.logoBytes!), fit: pw.BoxFit.contain),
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
          final picStaff = store.findStaff(finding.picId);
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
                          pw.SizedBox(height: 8),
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
              pw.Positioned(
                left: sigLeft,
                top: sigTop,
                child: renderQr(),
              ),
            if (includeSignature && (signerName.isNotEmpty || signerSignature != null))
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
            if (data.compositeImage.isEmpty)
              pw.Expanded(
                child: pw.Center(
                  child: pw.Text('Tidak ada gambar dokumentasi.'),
                ),
              )
            else
              pw.Container(
                width: double.infinity,
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.7)),
                padding: const pw.EdgeInsets.all(4),
                child: pw.Image(
                  pw.MemoryImage(base64Decode(data.compositeImage)),
                  width: PdfPageFormat.a4.width - 42 * 2 - 8,
                  fit: pw.BoxFit.contain,
                ),
              ),
          ],
        );
      },
    ),
  );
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

  @override
  void initState() {
    super.initState();
    _currentBytes = widget.bytes;
  }

  Future<void> _toggleSignature(bool show) async {
    widget.data.showSignature = show;
    final bytes = await buildPdf(widget.data, widget.store);
    await widget.store.saveInspection(widget.data);
    setState(() {
      _currentBytes = bytes;
      _rev++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final signer = widget.store.findStaff(widget.data.picSignerId);
    final hasSig = (signer?.signature != null || widget.data.signature != null);

    return Scaffold(
      body: MacShell(
        selected: 'Inspeksi Bulanan',
        onSelected: (value) => _navigateMacMenu(context, value),
        title: 'Preview PDF',
        actions: [
          Row(
            children: [
              const Text('Tampilkan TTD', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 8),
              Switch(
                value: widget.data.showSignature && hasSig,
                onChanged: hasSig ? _toggleSignature : null,
              ),
              if (!hasSig)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Tooltip(
                    message: 'PIC belum memiliki TTD di Master Staff',
                    child: Icon(
                      Icons.info_outline,
                      size: 16,
                      color: Colors.orange,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
        ],
        child: Theme(
          data: macLightTheme(),
          child: PdfPreview(
            key: ValueKey(_rev),
            build: (_) async => _currentBytes,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            allowPrinting: true,
            allowSharing: true,
          ),
        ),
      ),
    );
  }
}


