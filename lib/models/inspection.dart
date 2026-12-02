import 'common.dart';

class Finding {
  String text;
  String? picId;
  DateTime? target;
  Finding({String text = '', this.picId, this.target}) : text = clean(text);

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
       notes = cleanMultiline(notes);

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
