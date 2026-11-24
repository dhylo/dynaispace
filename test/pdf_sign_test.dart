import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';
import 'package:nkpdfsign/nkpdfsign.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pointycastle/export.dart' as pc;

class TestSigner {
  final SigningCredentials credentials;
  final String fingerprint;

  TestSigner({required this.credentials, required this.fingerprint});

  static Future<TestSigner> create(String companyName) async {
    final pair = CryptoUtils.generateRSAKeyPair(keySize: 2048);
    final privKey = pair.privateKey as pc.RSAPrivateKey;
    final pubKey = pair.publicKey as pc.RSAPublicKey;

    final dn = {'CN': companyName, 'O': companyName, 'C': 'ID'};
    final csrPem = X509Utils.generateRsaCsrPem(dn, privKey, pubKey);
    final certPem = X509Utils.generateSelfSignedCertificate(
      privKey,
      csrPem,
      365,
      issuer: dn,
    );

    final certBody = certPem
        .replaceAll('-----BEGIN CERTIFICATE-----', '')
        .replaceAll('-----END CERTIFICATE-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '')
        .trim();
    final certBytes = base64Decode(certBody);
    final fingerprint = sha256.convert(certBytes).toString().toUpperCase().substring(0, 16);

    return TestSigner(
      credentials: SigningCredentials(
        privateKey: privKey,
        certificateDer: certBytes,
      ),
      fingerprint: fingerprint,
    );
  }

  Future<Uint8List> sign(Uint8List pdfBytes) async {
    final signer = NkPdfSigner(credentials);
    return signer.sign(pdfBytes, reason: 'Test Sign', location: 'OpenCode');
  }
}

void main() async {
  print('--- Memulai Uji PDF & TTD Digital ---');
  
  final signer = await TestSigner.create('PT. TAMESTI PALIKSSA SEJAHTERA');
  print('Sertifikat dibuat. Fingerprint: ${signer.fingerprint}');

  final pdf = pw.Document();
  pdf.addPage(
    pw.Page(
      build: (context) => pw.Center(
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Text('LAPORAN INSPEKSI TAMESTI (TEST)', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 20),
            pw.Text('Dokumen ini ditandatangani secara digital untuk pengujian.'),
            pw.SizedBox(height: 40),
            pw.Container(
              width: 100,
              height: 100,
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: 'TAMESTI DIGITAL VERIFY v1\nFINGERPRINT: ${signer.fingerprint}',
              ),
            ),
          ],
        ),
      ),
    ),
  );

  final pdfBytes = await pdf.save();
  print('PDF Mentah dibuat (${pdfBytes.length} bytes)');

  final signedBytes = await signer.sign(pdfBytes);
  print('PDF Berhasil Ditandatangani (${signedBytes.length} bytes)');

  final outputFile = File('build/figcraft/test_inspection_signed.pdf');
  await outputFile.parent.create(recursive: true);
  await outputFile.writeAsBytes(signedBytes);

  print('File disimpan di: ${outputFile.path}');
  print('--- Uji Selesai ---');
}
