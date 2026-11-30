import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/receipt_scanner/data/scanned_receipt_model.dart';

final receiptAiServiceProvider = Provider<ReceiptAiService>((ref) {
  return ReceiptAiService();
});

class ReceiptAiService {
  late final GenerativeModel _model;

  ReceiptAiService() {
    // Gunakan JSON Mode murni tanpa responseSchema agar server tidak terkena 503 Deadline Expired
    _model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        temperature: 0.1,
      ),
    );
  }

  Future<ScannedReceipt> analyzeReceiptImage(File imageFile) async {
    final stopwatch = Stopwatch()..start();

    // 1. Kompres gambar ke ukuran ringan (~40-60 KB) agar upload instan
    final compressedBytes = await FlutterImageCompress.compressWithFile(
      imageFile.absolute.path,
      minWidth: 720,
      minHeight: 720,
      quality: 65,
      format: CompressFormat.jpeg,
    );

    final imageBytes = compressedBytes ?? await imageFile.readAsBytes();
    debugPrint(
      '🤖 [AI Scanner] Mengirim ${(imageBytes.length / 1024).toStringAsFixed(1)} KB ke Gemini...',
    );

    final today = DateTime.now().toIso8601String().split('T').first;
    final prompt = TextPart('''
Ekstrak informasi dari foto struk belanja, kwitansi, atau catatan tulisan tangan ini dan kembalikan HANYA dalam format JSON persis seperti struktur berikut:
{
  "merchantName": "Nama toko atau warung",
  "date": "$today",
  "category": "Pilih satu: Makanan & Minuman, Belanja Harian, Transportasi, Tagihan & Utilitas, Kesehatan, Hiburan, Lainnya",
  "totalAmount": 0,
  "notes": "Keterangan singkat jika ada",
  "items": [
    {"name": "Nama barang", "quantity": 1, "price": 0}
  ]
}
Aturan:
- Ubah singkatan tulisan tangan seperti "15rb" atau "15.000" menjadi angka bulat (15000).
- Gunakan tanggal "$today" jika tanggal tidak tertulis di struk.
- Pastikan totalAmount dan price berupa integer (angka bulat tanpa titik/koma).
''');

    final imagePart = InlineDataPart('image/jpeg', imageBytes);

    // 2. Auto-retry maksimal 2 kali jika server Google sedang sibuk (503)
    GenerateContentResponse? response;
    for (int attempt = 1; attempt <= 2; attempt++) {
      try {
        response = await _model.generateContent([
          Content.multi([prompt, imagePart]),
        ]);
        break;
      } catch (e) {
        if (attempt == 2 || !e.toString().contains('503')) rethrow;
        debugPrint('⚠️ Server sibuk (503), mencoba ulang...');
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    final rawText = response?.text;
    debugPrint(
      '🤖 [AI Scanner] Selesai dalam ${stopwatch.elapsedMilliseconds} ms: $rawText',
    );

    if (rawText == null || rawText.isEmpty) {
      throw Exception('AI tidak dapat membaca teks dari gambar tersebut.');
    }

    // Bersihkan markdown backticks jika ada sebelum decode JSON
    final cleanJson = rawText
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    final Map<String, dynamic> jsonMap = jsonDecode(cleanJson);
    return ScannedReceipt.fromJson(jsonMap);
  }

  /// Mengubah kalimat teks biasa (misal: "Makan siang nasi padang 28rb dan es teh 5rb")
  /// menjadi struktur ScannedReceipt secara otomatis menggunakan Gemini AI.
  Future<ScannedReceipt> parseNaturalLanguageExpense(String textInput) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final prompt = TextPart('''
Ubah kalimat catatan pengeluaran berikut menjadi format JSON persis seperti struktur di bawah ini.
Kalimat pengguna: "$textInput"

Struktur JSON yang wajib dikembalikan:
{
  "merchantName": "Nama toko/warung atau ringkasan keperluan utama",
  "date": "$today",
  "category": "Pilih satu: Makanan & Minuman, Belanja Harian, Transportasi, Tagihan & Utilitas, Kesehatan, Hiburan, Lainnya",
  "totalAmount": 0,
  "notes": "Catatan tambahan jika relevan",
  "items": [
    {"name": "Nama barang/item", "quantity": 1, "price": 0}
  ]
}
Aturan:
- Ubah singkatan seperti "28rb", "28k", "1,5jt" menjadi angka bulat (28000, 1500000).
- Jika pengguna menyebutkan beberapa barang dan harganya, masukkan masing-masing ke dalam array "items" dan jumlahkan ke dalam "totalAmount".
- Pastikan "price" adalah harga satuan per 1 quantity.
''');

    GenerateContentResponse? response;
    for (int attempt = 1; attempt <= 2; attempt++) {
      try {
        response = await _model.generateContent([Content.multi([prompt])]);
        break;
      } catch (e) {
        if (attempt == 2 || !e.toString().contains('503')) rethrow;
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    final rawText = response?.text;
    if (rawText == null || rawText.isEmpty) {
      throw Exception('AI tidak dapat memproses kalimat tersebut.');
    }

    final cleanJson = rawText
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    final Map<String, dynamic> jsonMap = jsonDecode(cleanJson);
    return ScannedReceipt.fromJson(jsonMap);
  }
}
