import 'dart:convert';
import 'dart:typed_data';

import 'models/inspection.dart';
import 'models/sla_evidence.dart';
import 'storage/image_storage.dart';

/// Envelope JSON portabel untuk satu pekerjaan (Inspeksi atau SLA Evidence).
/// Semua gambar disematkan sebagai base64 di [assets].
class WorkEnvelope {
  static const String formatName = 'dynaispace-work-export';
  static const String currentVersion = '1.0';

  final String format;
  final String version;
  final String exportedAt;
  final String kind;
  final List<Map<String, dynamic>> items;
  final Map<String, String> assets;

  WorkEnvelope({
    required this.format,
    required this.version,
    required this.exportedAt,
    required this.kind,
    required this.items,
    required this.assets,
  });

  Map<String, dynamic> toJson() => {
    'format': format,
    'version': version,
    'exportedAt': exportedAt,
    'kind': kind,
    'items': items,
    'assets': assets,
  };

  factory WorkEnvelope.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>?;
    final rawAssets = json['assets'] as Map<dynamic, dynamic>?;
    if (rawItems == null || rawAssets == null) {
      throw const FormatException('Struktur file tidak valid');
    }
    return WorkEnvelope(
      format: json['format'] as String? ?? '',
      version: json['version'] as String? ?? '',
      exportedAt: json['exportedAt'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      items: rawItems
          .map((e) => Map<String, dynamic>.from(e as Map<dynamic, dynamic>))
          .toList(),
      assets: rawAssets.map(
        (key, value) => MapEntry<String, String>(
          key.toString(),
          value.toString(),
        ),
      ),
    );
  }

  Uint8List toBytes() => Uint8List.fromList(
    utf8.encode(JsonEncoder.withIndent('  ').convert(toJson())),
  );

  factory WorkEnvelope.fromBytes(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('File bukan JSON object');
    }
    return WorkEnvelope.fromJson(decoded);
  }
}

class WorkExchange {
  static const String kindInspection = 'inspection';
  static const String kindSla = 'sla';

  static int _idSeq = 0;

  static String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_idSeq++}';

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static WorkEnvelope _envelope({
    required String kind,
    required List<Map<String, dynamic>> items,
    required Map<String, String> assets,
  }) {
    return WorkEnvelope(
      format: WorkEnvelope.formatName,
      version: WorkEnvelope.currentVersion,
      exportedAt: _now(),
      kind: kind,
      items: items,
      assets: assets,
    );
  }

  // ---------------------------------------------------------------- Export

  static Future<WorkEnvelope> exportInspection(Inspection item) async {
    final hashes = <String>{...item.images};
    if (item.compositeImage.isNotEmpty) hashes.add(item.compositeImage);

    final assets = <String, String>{};
    for (final hash in hashes) {
      if (hash.isEmpty) continue;
      final bytes = await ImageStorage.loadImage(hash);
      if (bytes.isNotEmpty) assets[hash] = base64Encode(bytes);
    }

    return _envelope(
      kind: kindInspection,
      items: [item.toJson()],
      assets: assets,
    );
  }

  static Future<WorkEnvelope> exportSlaEvidence(SlaEvidence item) async {
    final hashes = <String>{};
    for (final point in item.points) {
      hashes.addAll(point.fotos);
    }

    final assets = <String, String>{};
    for (final hash in hashes) {
      if (hash.isEmpty) continue;
      final bytes = await ImageStorage.loadImage(hash);
      if (bytes.isNotEmpty) assets[hash] = base64Encode(bytes);
    }

    return _envelope(
      kind: kindSla,
      items: [item.toJson()],
      assets: assets,
    );
  }

  // ---------------------------------------------------------------- Import

  static Future<List<Inspection>> importInspections(
    WorkEnvelope envelope,
  ) async {
    _validate(envelope, kindInspection);
    final remap = await _remapAssets(envelope.assets);

    final result = <Inspection>[];
    for (final raw in envelope.items) {
      final item = Map<String, dynamic>.from(raw);
      item['id'] = _newId();
      item['updatedAt'] = _now();
      item['images'] = _remapList(item['images'], remap);
      item['compositeImage'] = _remapValue(item['compositeImage'], remap);
      result.add(Inspection.fromJson(item));
    }
    return result;
  }

  static Future<List<SlaEvidence>> importSlaEvidences(
    WorkEnvelope envelope,
  ) async {
    _validate(envelope, kindSla);
    final remap = await _remapAssets(envelope.assets);

    final result = <SlaEvidence>[];
    for (final raw in envelope.items) {
      final item = Map<String, dynamic>.from(raw);
      item['id'] = _newId();
      item['updatedAt'] = _now();

      final rawPoints = item['points'] as List<dynamic>? ?? [];
      item['points'] = rawPoints.map((entry) {
        final point = Map<String, dynamic>.from(entry as Map<dynamic, dynamic>);
        point['fotos'] = _remapList(point['fotos'], remap);
        return point;
      }).toList();

      result.add(SlaEvidence.fromJson(item));
    }
    return result;
  }

  // ---------------------------------------------------------------- Internal

  static void _validate(WorkEnvelope envelope, String expectedKind) {
    if (envelope.format != WorkEnvelope.formatName) {
      throw const FormatException('Format file tidak dikenal');
    }
    if (envelope.version != WorkEnvelope.currentVersion) {
      throw const FormatException('Versi file tidak didukung');
    }
    if (envelope.kind != expectedKind) {
      throw const FormatException('Jenis pekerjaan tidak cocok');
    }
    if (envelope.items.isEmpty) {
      throw const FormatException('File tidak berisi pekerjaan');
    }
  }

  static Future<Map<String, String>> _remapAssets(
    Map<String, String> assets,
  ) async {
    final remap = <String, String>{};
    for (final entry in assets.entries) {
      final newHash = await ImageStorage.saveImportedImage(entry.value);
      if (newHash.isNotEmpty) remap[entry.key] = newHash;
    }
    return remap;
  }

  static String _remapValue(dynamic value, Map<String, String> remap) {
    if (value is! String) return '';
    return remap[value] ?? value;
  }

  static List<String> _remapList(dynamic value, Map<String, String> remap) {
    if (value is! List) return const [];
    return value
        .map((e) => _remapValue(e, remap))
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
