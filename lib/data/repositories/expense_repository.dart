import 'package:sqflite/sqflite.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/expense.dart';

class ExpenseRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  ExpenseRepository([AppDatabase? appDb])
    : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<Expense>> getAll({String? planId}) async {
    final db = await _db;
    final rows = await db.query(
      'expenses',
      where: planId == null ? null : 'plan_id = ?',
      whereArgs: planId == null ? null : [planId],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> search(String query) async {
    final db = await _db;
    final rows = await db.query(
      'expenses',
      where: 'description LIKE ? OR note LIKE ? OR category LIKE ?',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<Expense> insert(Expense expense) async {
    final db = await _db;
    await db.insert('expenses', expense.toMap());
    return expense;
  }

  Future<void> update(Expense expense) async {
    final db = await _db;
    await db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  Future<void> delete(Expense expense) async {
    final db = await _db;
    if (expense.receiptImage != null) {
      await FileStorage.instance.deleteIfExists(expense.receiptImage!);
    }
    await db.delete('expenses', where: 'id = ?', whereArgs: [expense.id]);
  }

  Future<double> total() async {
    final db = await _db;
    final rows = await db.rawQuery('SELECT SUM(amount) AS total FROM expenses');
    return (rows.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<double> totalForPlan(String planId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT SUM(amount) AS total FROM expenses WHERE plan_id = ?',
      [planId],
    );
    return (rows.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<Map<String, double>> totalsByCategory() async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT category, SUM(amount) AS total FROM expenses GROUP BY category',
    );
    return {
      for (final r in rows)
        r['category'] as String: (r['total'] as num).toDouble(),
    };
  }

  Future<List<Map<String, Object?>>> totalsByPlan() async {
    final db = await _db;
    return db.rawQuery(
      'SELECT plan_id, SUM(amount) AS total FROM expenses WHERE plan_id IS NOT NULL GROUP BY plan_id ORDER BY total DESC',
    );
  }
}
