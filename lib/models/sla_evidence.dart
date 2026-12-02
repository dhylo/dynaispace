import 'package:intl/intl.dart';

import 'common.dart';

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
    String lokasi = slaDefaultLocation,
    List<SlaPoint>? points,
    DateTime? updatedAt,
    this.isFinalized = false,
  }) : bulan = bulan ?? DateTime(DateTime.now().year, DateTime.now().month),
       lokasi = clean(lokasi),
       points = points ?? defaultSlaPoints(),
       updatedAt = updatedAt ?? DateTime.now();

  static List<SlaPoint> defaultSlaPoints() =>
      slaPointTitles.map((t) => SlaPoint(judul: t)).toList();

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
      lokasi: (json['lokasi'] ?? slaDefaultLocation) as String,
      points: points.length == 11 ? points : SlaEvidence.defaultSlaPoints(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      isFinalized: (json['isFinalized'] ?? false) as bool,
    );
  }
}
