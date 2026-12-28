import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt_scanner/data/scanned_receipt_model.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    ref.watch(appDatabaseProvider),
    FirebaseFirestore.instance,
    FirebaseStorage.instance,
  );
});

final userExpensesStreamProvider = StreamProvider<List<Expense>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(expenseRepositoryProvider).watchExpenses(user.uid);
});

class ExpenseRepository {
  final AppDatabase _localDb;
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final _uuid = const Uuid();

  ExpenseRepository(this._localDb, this._firestore, this._storage);

  Stream<List<Expense>> watchExpenses(String userId) {
    return _localDb.watchUserExpenses(userId);
  }

  /// Menyalin foto struk dari folder cache sementara ke direktori dokumen permanen aplikasi
  Future<String?> _persistImageLocally(
    String id,
    String? sourceImagePath,
  ) async {
    if (sourceImagePath == null || sourceImagePath.isEmpty) return null;
    final sourceFile = File(sourceImagePath);
    if (!sourceFile.existsSync()) return null;

    final appDir = await getApplicationDocumentsDirectory();
    final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
    if (!receiptsDir.existsSync()) {
      await receiptsDir.create(recursive: true);
    }

    final targetPath = p.join(receiptsDir.path, '$id.jpg');
    if (p.equals(sourceFile.path, targetPath)) {
      return targetPath;
    }

    // Kompres & simpan permanen agar hemat ruang penyimpanan lokal
    final compressed = await FlutterImageCompress.compressWithFile(
      sourceFile.absolute.path,
      minWidth: 960,
      minHeight: 960,
      quality: 75,
      format: CompressFormat.jpeg,
    );

    final targetFile = File(targetPath);
    if (compressed != null) {
      await targetFile.writeAsBytes(compressed, flush: true);
    } else {
      await sourceFile.copy(targetPath);
    }
    return targetPath;
  }

  /// Mengunggah foto struk ke Firebase Storage dan mengembalikan storage path-nya
  Future<String?> _uploadReceiptToStorage(
    String userId,
    String id,
    String? localImagePath,
  ) async {
    if (localImagePath == null || localImagePath.isEmpty) return null;
    final file = File(localImagePath);
    if (!file.existsSync()) return null;

    try {
      final storagePath = 'users/$userId/receipts/$id.jpg';
      final ref = _storage.ref(storagePath);
      await ref.putFile(file, SettableMetadata(contentType: 'image/jpeg'));
      return storagePath;
    } catch (_) {
      return null;
    }
  }

  /// Mengunduh foto struk dari Firebase Storage ke penyimpanan lokal jika belum ada di perangkat
  Future<String?> _downloadReceiptFromStorage(
    String id,
    String? storagePath,
  ) async {
    if (storagePath == null || storagePath.isEmpty) return null;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
      if (!receiptsDir.existsSync()) {
        await receiptsDir.create(recursive: true);
      }
      final targetPath = p.join(receiptsDir.path, '$id.jpg');
      final targetFile = File(targetPath);
      if (targetFile.existsSync()) return targetPath;

      await _storage.ref(storagePath).writeToFile(targetFile);
      return targetPath;
    } catch (_) {
      return null;
    }
  }

  /// Mengompres foto struk menjadi Base64 ringan (~30-80 KB) sebagai fallback
  /// backup ke Cloud Firestore jika Firebase Storage belum aktif (Spark Plan).
  Future<String?> _encodeReceiptBase64Fallback(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) return null;
    final file = File(localImagePath);
    if (!file.existsSync()) return null;

    try {
      Uint8List? bytes = await FlutterImageCompress.compressWithFile(
        file.absolute.path,
        minWidth: 720,
        minHeight: 720,
        quality: 55,
        format: CompressFormat.jpeg,
      );

      bytes ??= await file.readAsBytes();

      // Jika masih terlalu besar, kompres lebih agresif agar aman di bawah limit 1 MiB Firestore
      if (bytes.length > 250 * 1024) {
        final smaller = await FlutterImageCompress.compressWithList(
          bytes,
          minWidth: 540,
          minHeight: 540,
          quality: 40,
          format: CompressFormat.jpeg,
        );
        if (smaller.isNotEmpty) {
          bytes = smaller;
        }
      }

      // Batas aman maksimal 500 KB raw (~667 KB Base64) agar dokumen Firestore tidak pernah gagal simpan
      if (bytes.length > 500 * 1024) return null;

      return base64Encode(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Memulihkan foto struk dari Base64 Firestore ke penyimpanan lokal perangkat
  Future<String?> _restoreReceiptFromBase64(
    String id,
    String? base64Image,
  ) async {
    if (base64Image == null || base64Image.isEmpty) return null;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
      if (!receiptsDir.existsSync()) {
        await receiptsDir.create(recursive: true);
      }
      final targetPath = p.join(receiptsDir.path, '$id.jpg');
      final targetFile = File(targetPath);
      if (targetFile.existsSync()) return targetPath;

      final bytes = base64Decode(base64Image);
      await targetFile.writeAsBytes(bytes, flush: true);
      return targetPath;
    } catch (_) {
      return null;
    }
  }

  Future<void> _pushExpenseToFirestore({
    required String userId,
    required String id,
    required String merchantName,
    required int amount,
    required String category,
    required DateTime transactionDate,
    required List<Map<String, dynamic>> itemsList,
    String? notes,
    String? localImagePath,
    required bool isFromAi,
  }) async {
    final storagePath = await _uploadReceiptToStorage(
      userId,
      id,
      localImagePath,
    );

    // Fallback otomatis ke Base64 terkompresi di Firestore jika Firebase Storage tidak aktif
    final receiptBase64 = storagePath == null
        ? await _encodeReceiptBase64Fallback(localImagePath)
        : null;

    await _firestore
        .collection('users')
        .doc(userId)
        .collection('expenses')
        .doc(id)
        .set({
          'id': id,
          'merchantName': merchantName,
          'amount': amount,
          'category': category,
          'transactionDate': Timestamp.fromDate(transactionDate),
          'items': itemsList,
          'notes': notes,
          'receiptStoragePath': ?storagePath,
          'receiptImageBase64': ?receiptBase64,
          'isFromAi': isFromAi,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  /// Sinkronisasi 2 arah:
  /// 1. Push transaksi lokal yang belum tersinkron (`isSynced == false`) ke Cloud Firestore.
  /// 2. Pull data transaksi dari Cloud Firestore ke SQLite lokal (saat ganti perangkat / install ulang).
  Future<void> syncWithCloud(String userId) async {
    // 1. Push data offline yang tertunda (retry sync)
    final unsyncedList = await _localDb.getUnsyncedExpenses(userId);
    for (final item in unsyncedList) {
      try {
        final List<Map<String, dynamic>> decodedItems =
            item.itemsJson != null && item.itemsJson!.isNotEmpty
            ? List<Map<String, dynamic>>.from(
                jsonDecode(item.itemsJson!) as List,
              )
            : [];

        await _pushExpenseToFirestore(
          userId: userId,
          id: item.id,
          merchantName: item.merchantName,
          amount: item.amount,
          category: item.category,
          transactionDate: item.transactionDate,
          itemsList: decodedItems,
          notes: item.notes,
          localImagePath: item.imagePath,
          isFromAi: item.isFromAi,
        );

        await _localDb.insertExpense(
          item.toCompanion(false).copyWith(isSynced: const Value(true)),
        );
      } catch (_) {
        // Jika masih offline atau gagal, biarkan tetap isSynced = false untuk dicoba lagi nanti
      }
    }

    // 2. Pull data dari Cloud Firestore ke SQLite lokal
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .get();

      final existingLocal = await _localDb.getUserExpenses(userId);
      final localMap = {for (final e in existingLocal) e.id: e};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final id = (data['id'] as String?) ?? doc.id;

        // Jangan timpa data lokal yang sedang menunggu antrean upload
        final currentLocal = localMap[id];
        if (currentLocal != null && !currentLocal.isSynced) continue;

        final rawItems = data['items'] as List<dynamic>?;
        final itemsJsonString = rawItems != null && rawItems.isNotEmpty
            ? jsonEncode(rawItems)
            : null;

        DateTime txDate = DateTime.now();
        final rawDate = data['transactionDate'];
        if (rawDate is Timestamp) {
          txDate = rawDate.toDate();
        } else if (rawDate is String) {
          txDate = DateTime.tryParse(rawDate) ?? DateTime.now();
        }

        final cloudStoragePath = data['receiptStoragePath'] as String?;
        final cloudReceiptBase64 = data['receiptImageBase64'] as String?;
        final hasCloudImage =
            (cloudStoragePath != null && cloudStoragePath.isNotEmpty) ||
            (cloudReceiptBase64 != null && cloudReceiptBase64.isNotEmpty);

        String? resolvedImagePath = currentLocal?.imagePath;
        final hasLocalImage =
            resolvedImagePath != null && File(resolvedImagePath).existsSync();

        if (!hasLocalImage) {
          resolvedImagePath = await _downloadReceiptFromStorage(
            id,
            cloudStoragePath,
          );
          resolvedImagePath ??= await _restoreReceiptFromBase64(
            id,
            cloudReceiptBase64,
          );
        } else if (!hasCloudImage) {
          // Backfill otomatis: foto lokal ada tetapi belum ter-backup ke cloud
          final uploadedPath = await _uploadReceiptToStorage(
            userId,
            id,
            resolvedImagePath,
          );
          final fallbackBase64 = uploadedPath == null
              ? await _encodeReceiptBase64Fallback(resolvedImagePath)
              : null;
          if (uploadedPath != null || fallbackBase64 != null) {
            try {
              await _firestore
                  .collection('users')
                  .doc(userId)
                  .collection('expenses')
                  .doc(id)
                  .set({
                    'receiptStoragePath': ?uploadedPath,
                    'receiptImageBase64': ?fallbackBase64,
                    'updatedAt': FieldValue.serverTimestamp(),
                  }, SetOptions(merge: true));
            } catch (_) {}
          }
        }

        final companion = ExpensesCompanion(
          id: Value(id),
          userId: Value(userId),
          merchantName: Value(
            (data['merchantName'] as String?) ?? 'Toko / Warung',
          ),
          amount: Value((data['amount'] as num?)?.toInt() ?? 0),
          category: Value((data['category'] as String?) ?? 'Lainnya'),
          transactionDate: Value(txDate),
          itemsJson: Value(itemsJsonString),
          notes: Value(data['notes'] as String?),
          imagePath: Value(resolvedImagePath),
          isFromAi: Value((data['isFromAi'] as bool?) ?? false),
          isSynced: const Value(true),
        );

        await _localDb.insertExpense(companion);
      }
    } catch (_) {
      // Abaikan jika perangkat sedang offline saat pull
    }
  }

  static List<ScannedReceiptItem> parseItemsJson(String? itemsJson) {
    if (itemsJson == null || itemsJson.isEmpty) return [];
    try {
      final decoded = jsonDecode(itemsJson) as List<dynamic>;
      return decoded
          .map((e) => ScannedReceiptItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addExpense({
    String? existingId,
    required String userId,
    required String merchantName,
    required int amount,
    required String category,
    required DateTime transactionDate,
    String? notes,
    String? imagePath,
    List<ScannedReceiptItem>? items,
    bool isFromAi = false,
  }) async {
    final id = existingId ?? _uuid.v4();
    final itemsMapList = items?.map((e) => e.toJson()).toList() ?? [];
    final itemsJsonString = itemsMapList.isNotEmpty
        ? jsonEncode(itemsMapList)
        : null;

    // Salin foto struk dari folder cache ke penyimpanan permanen aplikasi
    final permanentImagePath = await _persistImageLocally(id, imagePath);

    // 1. Simpan instan ke database lokal (Drift SQLite)
    final companion = ExpensesCompanion(
      id: Value(id),
      userId: Value(userId),
      merchantName: Value(merchantName),
      amount: Value(amount),
      category: Value(category),
      transactionDate: Value(transactionDate),
      itemsJson: Value(itemsJsonString),
      notes: Value(notes),
      imagePath: Value(permanentImagePath),
      isFromAi: Value(isFromAi),
      isSynced: const Value(false),
    );

    await _localDb.insertExpense(companion);

    // 2. Sinkronkan ke Cloud Firestore & Firebase Storage di latar belakang
    try {
      await _pushExpenseToFirestore(
        userId: userId,
        id: id,
        merchantName: merchantName,
        amount: amount,
        category: category,
        transactionDate: transactionDate,
        itemsList: itemsMapList,
        notes: notes,
        localImagePath: permanentImagePath,
        isFromAi: isFromAi,
      );

      // Tandai sudah tersinkronisasi jika sukses upload ke Firestore
      await _localDb.insertExpense(
        companion.copyWith(isSynced: const Value(true)),
      );
    } catch (_) {
      // Jika sedang offline, data tetap aman di SQLite lokal dan akan di-sync ulang oleh syncWithCloud()
    }
  }

  Future<void> deleteExpense(String userId, String expenseId) async {
    await _localDb.deleteExpenseById(expenseId);
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .doc(expenseId)
          .delete();
    } catch (_) {}
  }

  Future<void> restoreExpense(Expense expense) async {
    await addExpense(
      existingId: expense.id,
      userId: expense.userId,
      merchantName: expense.merchantName,
      amount: expense.amount,
      category: expense.category,
      transactionDate: expense.transactionDate,
      notes: expense.notes,
      imagePath: expense.imagePath,
      items: parseItemsJson(expense.itemsJson),
      isFromAi: expense.isFromAi,
    );
  }

  Future<File> _getBudgetFile(String userId) async {
    final appDir = await getApplicationDocumentsDirectory();
    return File(p.join(appDir.path, 'budget_$userId.json'));
  }

  /// Mengambil target budget bulanan dari penyimpanan lokal (atau Cloud Firestore jika belum ada)
  Future<int> getMonthlyBudget(String userId) async {
    int localBudget = 0;
    try {
      final file = await _getBudgetFile(userId);
      if (file.existsSync()) {
        final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        localBudget = (map['monthlyBudget'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}

    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        final cloudBudget = (doc.data()?['monthlyBudget'] as num?)?.toInt();
        if (cloudBudget != null) {
          final file = await _getBudgetFile(userId);
          await file.writeAsString(jsonEncode({'monthlyBudget': cloudBudget}));
          return cloudBudget;
        }
      }
    } catch (_) {}

    return localBudget;
  }

  /// Menyimpan target budget bulanan ke penyimpanan lokal dan Cloud Firestore
  Future<void> setMonthlyBudget(String userId, int budget) async {
    try {
      final file = await _getBudgetFile(userId);
      await file.writeAsString(jsonEncode({'monthlyBudget': budget}));
    } catch (_) {}

    try {
      await _firestore.collection('users').doc(userId).set({
        'monthlyBudget': budget,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
