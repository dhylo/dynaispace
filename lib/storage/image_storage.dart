import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

  /// Simpan gambar hasil import dengan penanda unik agar hash-nya berbeda
  /// dari file sumber. Byte tambahan di akhir PNG/JPEG diabaikan decoder,
  /// sehingga gambar tetap valid tanpa mengubah pola nama file `<hash>.png`.
  static int _importSeq = 0;

  /// Murni: menambahkan penanda unik di akhir byte gambar.
  static Uint8List tagImportedBytes(Uint8List bytes, String nonce) =>
      Uint8List.fromList([
        ...bytes,
        ...utf8.encode('\nDYNAISpace-import:$nonce'),
      ]);

  static Future<String> saveImportedImage(String base64Data) async {
    final bytes = base64Decode(base64Data);
    if (!isValidImageBytes(bytes)) return '';
    final nonce = '${DateTime.now().microsecondsSinceEpoch}-${_importSeq++}';
    return saveImage(base64Encode(tagImportedBytes(bytes, nonce)));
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
