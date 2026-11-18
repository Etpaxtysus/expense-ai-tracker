import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../auth/data/auth_repository.dart';
import '../../receipt_scanner/data/scanned_receipt_model.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    ref.watch(appDatabaseProvider),
    FirebaseFirestore.instance,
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
  final _uuid = const Uuid();

  ExpenseRepository(this._localDb, this._firestore);

  Stream<List<Expense>> watchExpenses(String userId) {
    return _localDb.watchUserExpenses(userId);
  }

  Future<void> addExpense({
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
    final id = _uuid.v4();
    final itemsJsonString = items != null && items.isNotEmpty
        ? jsonEncode(items.map((e) => e.toJson()).toList())
        : null;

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
      imagePath: Value(imagePath),
      isFromAi: Value(isFromAi),
      isSynced: const Value(false),
    );

    await _localDb.insertExpense(companion);

    // 2. Sinkronkan ke Cloud Firestore di latar belakang
    try {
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
            'items': items?.map((e) => e.toJson()).toList() ?? [],
            'notes': notes,
            'isFromAi': isFromAi,
            'createdAt': FieldValue.serverTimestamp(),
          });

      // Tandai sudah tersinkronisasi jika sukses upload ke Firestore
      await _localDb.insertExpense(
        companion.copyWith(isSynced: const Value(true)),
      );
    } catch (_) {
      // Jika sedang offline, data tetap aman di SQLite lokal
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
}
