import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'app_database.g.dart';

class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get merchantName => text()();
  IntColumn get amount => integer()();
  TextColumn get category => text()();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get itemsJson =>
      text().nullable()(); // Menyimpan rincian item dalam JSON string
  TextColumn get notes => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  BoolColumn get isFromAi => boolean().withDefault(const Constant(false))();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Expenses])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  Stream<List<Expense>> watchUserExpenses(String uid) {
    return (select(expenses)
          ..where((t) => t.userId.equals(uid))
          ..orderBy([
            (t) => OrderingTerm(
              expression: t.transactionDate,
              mode: OrderingMode.desc,
            ),
          ]))
        .watch();
  }

  Future<List<Expense>> getUserExpenses(String uid) {
    return (select(expenses)..where((t) => t.userId.equals(uid))).get();
  }

  Future<List<Expense>> getUnsyncedExpenses(String uid) {
    return (select(expenses)
          ..where((t) => t.userId.equals(uid) & t.isSynced.equals(false)))
        .get();
  }

  Future<void> insertExpense(ExpensesCompanion entry) =>
      into(expenses).insertOnConflictUpdate(entry);

  Future<void> deleteExpenseById(String id) =>
      (delete(expenses)..where((t) => t.id.equals(id))).go();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'expense_tracker.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});
