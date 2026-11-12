import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';
import 'package:nkpdfsign/nkpdfsign.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart' as pc;

class AppSigner {
  final String certPem;
  final String keyPem;
  final String fingerprint;
  final SigningCredentials credentials;

  AppSigner({
    required this.certPem,
    required this.keyPem,
    required this.fingerprint,
    required this.credentials,
  });

  static Future<AppSigner?> loadOrCreate(String companyName) async {
    try {
      final appDir = await getApplicationSupportDirectory();
      final signDir = Directory(p.join(appDir.path, 'signing'));
      if (!await signDir.exists()) {
        await signDir.create(recursive: true);
      }

      final certFile = File(p.join(signDir.path, 'cert.pem'));
      final keyFile = File(p.join(signDir.path, 'key.pem'));

      String cPem, kPem;

      if (await certFile.exists() && await keyFile.exists()) {
        cPem = await certFile.readAsString();
        kPem = await keyFile.readAsString();
      } else {
        // Create new self-signed certificate
        final pair = CryptoUtils.generateRSAKeyPair(keySize: 2048);
        final privKey = pair.privateKey as pc.RSAPrivateKey;
        final pubKey = pair.publicKey as pc.RSAPublicKey;

        kPem = CryptoUtils.encodeRSAPrivateKeyToPem(privKey);
        
        final dn = {
          'CN': companyName,
          'O': companyName,
          'C': 'ID',
        };

        final csrPem = X509Utils.generateRsaCsrPem(dn, privKey, pubKey);
        cPem = X509Utils.generateSelfSignedCertificate(
          privKey,
          csrPem,
          365 * 5, // 5 years
          issuer: dn,
        );

        await certFile.writeAsString(cPem);
        await keyFile.writeAsString(kPem);
      }

      final certBody = cPem
          .replaceAll('-----BEGIN CERTIFICATE-----', '')
          .replaceAll('-----END CERTIFICATE-----', '')
          .replaceAll('\n', '')
          .replaceAll('\r', '')
          .trim();
      final certBytes = base64Decode(certBody);
      final fingerprint = sha256.convert(certBytes).toString().toUpperCase().substring(0, 16);

      final credentials = SigningCredentials(
        privateKey: CryptoUtils.rsaPrivateKeyFromPem(kPem),
        certificateDer: certBytes,
      );

      return AppSigner(
        certPem: cPem,
        keyPem: kPem,
        fingerprint: fingerprint,
        credentials: credentials,
      );
    } catch (e) {
      print('Error loading/creating signer: $e');
      return null;
    }
  }

  Future<Uint8List> signPdf(Uint8List pdfBytes, {String? reason, String? location, String? name}) async {
    try {
      final signer = NkPdfSigner(credentials);
      return signer.sign(
        pdfBytes,
        reason: reason ?? 'Laporan Inspeksi BUJP',
        location: location ?? 'Indonesia',
        signerName: name,
      );
    } catch (e) {
      print('Signing failed: $e');
      return pdfBytes; // Fallback to unsigned
    }
  }
}
