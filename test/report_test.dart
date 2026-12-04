import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:dynaispace/main.dart';
import 'package:dynaispace/models/inspection.dart';
import 'package:dynaispace/models/sla_evidence.dart';

void main() {
  Inspection buildInspection({
    required String id,
    required bool isFinalized,
    required DateTime updatedAt,
    List<String>? images,
    String compositeImage = '',
  }) {
    return Inspection(
      id: id,
      date: DateTime(2026, 1, 15),
      unitId: 'u1',
      isFinalized: isFinalized,
      findings: const [],
      images: images ?? const [],
      compositeImage: compositeImage,
      updatedAt: updatedAt,
    );
  }

  group('Inspection JSON', () {
    test('round trip preserves images and updatedAt', () {
      final original = buildInspection(
        id: '1',
        isFinalized: false,
        updatedAt: DateTime(2026, 1, 15, 10, 30),
        images: const ['file://C:/images/a.png'],
        compositeImage: 'legacy-grid',
      );

      final decoded = Inspection.fromJson(jsonDecode(jsonEncode(original.toJson())));

      expect(decoded.id, '1');
      expect(decoded.images, ['file://C:/images/a.png']);
      expect(decoded.compositeImage, 'legacy-grid');
      expect(decoded.updatedAt, DateTime(2026, 1, 15, 10, 30));
      expect(decoded.isFinalized, isFalse);
    });

    test('finalized sets isFinalized to true', () {
      final decoded = Inspection.fromJson(
        buildInspection(
          id: '2',
          isFinalized: true,
          updatedAt: DateTime(2026, 1, 16),
        ).toJson(),
      );
      expect(decoded.isFinalized, isTrue);
    });

    test('legacy report without updatedAt defaults to isFinalized=false and old timestamp', () {
      final legacy = {
        'id': 'old',
        'date': '2025-12-01T00:00:00.000',
        'unitId': 'u1',
        'findings': [],
        'compositeImage': 'legacy-grid',
      };
      final decoded = Inspection.fromJson(legacy);
      expect(decoded.isFinalized, isFalse);
      expect(decoded.images, isEmpty);
      expect(decoded.compositeImage, 'legacy-grid');
    });
  });

  group('Draft ordering', () {
    test('DRAFT (isFinalized=false) first, newest updatedAt first within same status', () {
      final list = [
        buildInspection(
          id: 'final-new',
          isFinalized: true,
          updatedAt: DateTime(2026, 1, 20),
        ),
        buildInspection(
          id: 'draft-old',
          isFinalized: false,
          updatedAt: DateTime(2026, 1, 10),
        ),
        buildInspection(
          id: 'final-old',
          isFinalized: true,
          updatedAt: DateTime(2026, 1, 19),
        ),
        buildInspection(
          id: 'draft-new',
          isFinalized: false,
          updatedAt: DateTime(2026, 1, 18),
        ),
      ];

      list.sort(compareInspectionsForList);

      expect(
        list.map((item) => item.id).toList(),
        ['draft-new', 'draft-old', 'final-new', 'final-old'],
      );
    });
  });

  group('SlaEvidence sort', () {
    test('draft di puncak per bulan, finalized tetap di bawahnya', () {
      final list = <SlaEvidence>[
        SlaEvidence(
          id: 'nov-final',
          bulan: DateTime(2026, 11),
          lokasi: 'UP3',
          updatedAt: DateTime(2026, 11, 10),
          isFinalized: true,
        ),
        SlaEvidence(
          id: 'oct-draft-old',
          bulan: DateTime(2026, 10),
          lokasi: 'ULP',
          updatedAt: DateTime(2026, 10, 5),
        ),
        SlaEvidence(
          id: 'oct-final-new',
          bulan: DateTime(2026, 10),
          lokasi: 'ULP',
          updatedAt: DateTime(2026, 10, 20),
          isFinalized: true,
        ),
        SlaEvidence(
          id: 'oct-draft-new',
          bulan: DateTime(2026, 10),
          lokasi: 'ULP',
          updatedAt: DateTime(2026, 10, 25),
        ),
        SlaEvidence(
          id: 'sep-final',
          bulan: DateTime(2026, 9),
          lokasi: 'ULP',
          updatedAt: DateTime(2026, 9, 15),
          isFinalized: true,
        ),
      ];

      list.sort(compareSlaEvidenceForList);

      expect(
        list.map((item) => '${item.id} (${item.isFinalized ? 'final' : 'draft'})').toList(),
        [
          'oct-draft-new (draft)',
          'oct-draft-old (draft)',
          'nov-final (final)',
          'oct-final-new (final)',
          'sep-final (final)',
        ],
      );
    });
  });

  group('SlaEvidence edit', () {
    test('clone tidak mengubah objek asli, updatedAt ikut tersimpan', () {
      final original = SlaEvidence(
        id: 'sla-1',
        bulan: DateTime(2026, 1),
        lokasi: 'UP3',
        updatedAt: DateTime(2026, 1, 1, 8, 30),
      );
      final clone = SlaEvidence.fromJson(original.toJson());
      clone.lokasi = 'UP3 BARU';
      clone.isFinalized = true;
      clone.updatedAt = DateTime(2026, 1, 2, 14, 32);

      expect(original.lokasi, 'UP3');
      expect(original.isFinalized, isFalse);
      expect(original.updatedAt, DateTime(2026, 1, 1, 8, 30));

      final decoded = SlaEvidence.fromJson(clone.toJson());
      expect(decoded.lokasi, 'UP3 BARU');
      expect(decoded.isFinalized, isTrue);
      expect(decoded.updatedAt, DateTime(2026, 1, 2, 14, 32));
    });
  });
}
