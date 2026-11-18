import 'dart:io';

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
    } finally {
      scanner.close();
    }
  }
}
