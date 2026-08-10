import 'package:sqflite/sqflite.dart';

import '../../core/services/file_storage.dart';
import '../database/app_database.dart';
import '../models/plan.dart';

class PlanRepository {
  final AppDatabase _appDb;
  Database? _overrideDb;

  PlanRepository([AppDatabase? appDb]) : _appDb = appDb ?? AppDatabase.instance;

  Future<Database> get _db async => _overrideDb ?? await _appDb.database;

  void useDb(Database db) => _overrideDb = db;

  Future<List<Plan>> getAll({bool includeArchived = false}) async {
    final db = await _db;
    final rows = await db.query(
      'plans',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'start_date ASC',
    );
    return rows.map(Plan.fromMap).toList();
  }

  Future<List<Plan>> getUpcoming({int limit = 20}) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = await db.query(
      'plans',
      where:
          'is_archived = 0 AND status != ? AND status != ? AND start_date >= ?',
      whereArgs: ['completed', 'cancelled', now],
      orderBy: 'start_date ASC',
      limit: limit,
    );
    return rows.map(Plan.fromMap).toList();
  }

  Future<List<Plan>> getRecent() async {
    final db = await _db;
    final rows = await db.query(
      'plans',
      where: 'is_archived = 0',
      orderBy: 'updated_at DESC',
      limit: 50,
    );
    return rows.map(Plan.fromMap).toList();
  }

  Future<Plan?> getById(String id) async {
    final db = await _db;
    final rows = await db.query('plans', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Plan.fromMap(rows.first);
  }

  Future<Plan> insert(Plan plan) async {
    final db = await _db;
    await db.insert('plans', plan.toMap());
    return plan;
  }

  Future<void> update(Plan plan) async {
    final db = await _db;
    await db.update(
      'plans',
      plan.toMap(),
      where: 'id = ?',
      whereArgs: [plan.id],
    );
  }

  Future<void> delete(String id) async {
    final plan = await getById(id);
    final db = await _db;
    if (plan != null && plan.coverImage != null) {
      await FileStorage.instance.deleteIfExists(plan.coverImage!);
    }
    await db.delete('plans', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setArchived(String id, bool archived) async {
    final db = await _db;
    await db.update(
      'plans',
      {
        'is_archived': archived ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Plan?> upcomingPlan() async {
    final upcoming = await getUpcoming(limit: 1);
    return upcoming.isEmpty ? null : upcoming.first;
  }

  Future<List<ScheduleItem>> scheduleItems(String planId) async {
    final db = await _db;
    final rows = await db.query(
      'schedule_items',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'sort_order ASC',
    );
    return rows.map(ScheduleItem.fromMap).toList();
  }

  Future<ScheduleItem> insertScheduleItem(ScheduleItem item) async {
    final db = await _db;
    await db.insert('schedule_items', item.toMap());
    return item;
  }

  Future<void> updateScheduleItem(ScheduleItem item) async {
    final db = await _db;
    await db.update(
      'schedule_items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> deleteScheduleItem(String id) async {
    final db = await _db;
    await db.delete('schedule_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ChecklistItem>> checklistItems(String planId) async {
    final db = await _db;
    final rows = await db.query(
      'checklist_items',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'sort_order ASC',
    );
    return rows.map(ChecklistItem.fromMap).toList();
  }

  Future<ChecklistItem> insertChecklistItem(ChecklistItem item) async {
    final db = await _db;
    await db.insert('checklist_items', item.toMap());
    return item;
  }

  Future<void> updateChecklistItem(ChecklistItem item) async {
    final db = await _db;
    await db.update(
      'checklist_items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> deleteChecklistItem(String id) async {
    final db = await _db;
    await db.delete('checklist_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<double> actualSpending(String planId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT SUM(amount) AS total FROM expenses WHERE plan_id = ?',
      [planId],
    );
    return (rows.first['total'] as num?)?.toDouble() ?? 0;
  }
}
