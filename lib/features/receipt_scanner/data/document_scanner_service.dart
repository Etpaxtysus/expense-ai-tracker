import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

final documentScannerServiceProvider = Provider<DocumentScannerService>((ref) {
  return DocumentScannerService();
});

class DocumentScannerService {
  Future<File?> scanReceipt() async {
    final options = DocumentScannerOptions(
      documentFormats: const {DocumentFormat.jpeg},
      mode: ScannerMode
          .full, // Mengaktifkan auto-crop dan filter peningkat ketajaman teks
      pageLimit: 1,
      isGalleryImport:
          true, // Memungkinkan user memilih foto struk dari galeri juga
    );

    final scanner = DocumentScanner(options: options);
    try {
      final result = await scanner.scanDocument();
      final images = result.images;
      if (images != null && images.isNotEmpty) {
        return File(images.first);
      }
      return null;
    } on PlatformException catch (e) {
      // ML Kit Document Scanner melempar PlatformException("DocumentScanner", "Operation cancelled")
      // ketika pengguna menekan tombol Back / Batal pada kamera atau galeri.
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('cancel') || msg.contains('abort')) {
        return null;
      }
      rethrow;
    } on TypeError {
      // Tangani jika plugin mengembalikan hasil null saat pengguna membatalkan
      return null;
    } finally {
      try {
        await scanner.close();
      } catch (_) {}
    }
  }
}
