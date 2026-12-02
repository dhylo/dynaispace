import 'common.dart';

class Location {
  String id;
  String name;

  Location({required this.id, required String name}) : name = clean(name);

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
    : name = clean(name);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'locationId': locationId,
  };

  factory Unit.fromJson(Map<String, dynamic> json) {
    final legacyCode = clean(json['code'] as String?);
    return Unit(
      id: json['id'] as String,
      name: json['name'] as String,
      locationId: (json['locationId'] as String?)?.trim().isNotEmpty == true
          ? json['locationId'] as String
          : locationIdForName(legacyCode),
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
  }) : name = clean(name),
       position = clean(position);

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
    : name = clean(name),
      position = clean(position);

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
