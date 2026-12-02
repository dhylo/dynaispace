import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dynaispace/models/inspection.dart';
import 'package:dynaispace/models/sla_evidence.dart';
import 'package:dynaispace/storage/image_storage.dart';
import 'package:dynaispace/work_exchange.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Inspection _inspection({
  String id = 'ins-1',
  DateTime? updatedAt,
  List<String> images = const [],
}) {
  return Inspection(
    id: id,
    date: DateTime(2026, 1, 15),
    updatedAt: updatedAt ?? DateTime(2026, 1, 15, 10, 30),
    unitId: 'u1',
    findings: const [],
    notes: 'catatan',
    images: images,
  );
}

void main() {
  group('WorkEnvelope', () {
    test('round trip lewat bytes mempertahankan isi', () async {
      final envelope = await WorkExchange.exportInspection(_inspection());
      final decoded = WorkEnvelope.fromBytes(envelope.toBytes());

      expect(decoded.format, WorkEnvelope.formatName);
      expect(decoded.version, WorkEnvelope.currentVersion);
      expect(decoded.kind, WorkExchange.kindInspection);
      expect(decoded.items.single['id'], 'ins-1');
      expect(decoded.items.single['notes'], 'catatan');
    });

    test('export menyematkan gambar sebagai base64', () async {
      final png = img.encodePng(img.Image(width: 1, height: 1));
      final base64 = base64Encode(png);
      final envelope = await WorkExchange.exportInspection(
        _inspection(images: [base64]),
      );

      expect(envelope.assets.length, 1);
      expect(envelope.assets.values.single, base64);
    });

    test('file bukan JSON ditolak', () {
      expect(
        () => WorkEnvelope.fromBytes(Uint8List.fromList(utf8.encode('bukan json'))),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Import Inspeksi', () {
    test('id dan updatedAt baru, data lain tetap', () async {
      final envelope = WorkEnvelope(
        format: WorkEnvelope.formatName,
        version: WorkEnvelope.currentVersion,
        exportedAt: DateTime.now().toUtc().toIso8601String(),
        kind: WorkExchange.kindInspection,
        items: [_inspection().toJson()],
        assets: const {},
      );

      final imported = await WorkExchange.importInspections(envelope);
      final item = imported.single;

      expect(item.id, isNot('ins-1'));
      expect(item.updatedAt, isNot(DateTime(2026, 1, 15, 10, 30)));
      expect(item.unitId, 'u1');
      expect(item.notes, 'catatan');
    });

    test('jenis file salah ditolak', () async {
      final envelope = WorkEnvelope(
        format: WorkEnvelope.formatName,
        version: WorkEnvelope.currentVersion,
        exportedAt: DateTime.now().toUtc().toIso8601String(),
        kind: WorkExchange.kindSla,
        items: const [],
        assets: const {},
      );
      expect(
        () => WorkExchange.importInspections(envelope),
        throwsA(isA<FormatException>()),
      );
    });

    test('id unik untuk beberapa kali import', () async {
      final ids = <String>{};
      for (var i = 0; i < 5; i++) {
        final result = await WorkExchange.importInspections(
          WorkEnvelope(
            format: WorkEnvelope.formatName,
            version: WorkEnvelope.currentVersion,
            exportedAt: DateTime.now().toUtc().toIso8601String(),
            kind: WorkExchange.kindInspection,
            items: [_inspection(id: 'sama').toJson()],
            assets: const {},
          ),
        );
        ids.add(result.single.id);
      }
      expect(ids.length, 5);
    });
  });

  group('Import SLA', () {
    test('id baru dan points tetap', () async {
      final sla = SlaEvidence(
        id: 'sla-1',
        bulan: DateTime(2026, 1),
        lokasi: 'UP3',
        points: [
          SlaPoint(judul: 'PATROL', fotos: const ['f1'], noActivity: true),
          ...List.generate(
            10,
            (i) => SlaPoint(judul: 'POINT ${i + 2}'),
          ),
        ],
      );
      final envelope = await WorkExchange.exportSlaEvidence(sla);
      final imported = await WorkExchange.importSlaEvidences(
        WorkEnvelope(
          format: envelope.format,
          version: envelope.version,
          exportedAt: envelope.exportedAt,
          kind: envelope.kind,
          items: envelope.items,
          assets: const {},
        ),
      );
      final item = imported.single;
      expect(item.id, isNot('sla-1'));
      expect(item.points.first.judul, 'PATROL');
      expect(item.points.first.noActivity, isTrue);
      expect(item.points.first.fotos, ['f1']);
    });
  });

  group('Re-hash aset', () {
    test('hash berbeda tapi byte tetap gambar valid', () {
      final png = Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));
      final tagged = ImageStorage.tagImportedBytes(png, 'nonce-1');

      expect(sha256.convert(tagged).toString(),
          isNot(sha256.convert(png).toString()));
      expect(isValidImageBytes(tagged), isTrue);
      expect(img.decodeImage(tagged), isNotNull);
    });
  });
}
