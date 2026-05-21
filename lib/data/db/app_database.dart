import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/bill.dart';
import '../models/asset.dart';

class AppDatabase {
  static Database? _instance;
  static final _initCompleter = Completer<Database>();

  static Future<Database> get instance async {
    if (_instance != null) return _instance!;
    _instance = await _initDatabase();
    _initCompleter.complete(_instance!);
    return _instance!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'chatbill_database.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE bills (
            id TEXT PRIMARY KEY,
            amount REAL NOT NULL,
            description TEXT NOT NULL,
            category_id TEXT NOT NULL,
            type TEXT NOT NULL,
            timestamp INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE assets (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            amount REAL NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute('CREATE INDEX idx_bills_timestamp ON bills(timestamp)');
        await db.execute('CREATE INDEX idx_assets_created_at ON assets(created_at)');
      },
    );
  }

  static Future<void> close() async {
    final db = _instance;
    if (db != null) {
      await db.close();
      _instance = null;
    }
  }
}

class BillDao {
  final Database _db;

  BillDao(this._db);

  Future<List<Bill>> getAllBills() async {
    final maps = await _db.query('bills', orderBy: 'timestamp DESC');
    return maps.map((m) => Bill.fromMap(m)).toList();
  }

  Stream<List<Bill>> watchAllBills() {
    return _db.query('bills', orderBy: 'timestamp DESC').asStream().map(
          (maps) => maps.map((m) => Bill.fromMap(m)).toList(),
        );
  }

  Future<List<Bill>> getBillsByTimeRange(int startTime, int endTime) async {
    final maps = await _db.query(
      'bills',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [startTime, endTime],
      orderBy: 'timestamp DESC',
    );
    return maps.map((m) => Bill.fromMap(m)).toList();
  }

  Stream<List<Bill>> watchBillsByTimeRange(int startTime, int endTime) {
    return _db
        .query(
      'bills',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [startTime, endTime],
      orderBy: 'timestamp DESC',
    )
        .asStream()
        .map((maps) => maps.map((m) => Bill.fromMap(m)).toList());
  }

  Future<double> getTotalExpense(int startTime, int endTime) async {
    final result = await _db.rawQuery(
      "SELECT SUM(amount) as total FROM bills WHERE type = 'EXPENSE' AND timestamp >= ? AND timestamp < ?",
      [startTime, endTime],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getTotalIncome(int startTime, int endTime) async {
    final result = await _db.rawQuery(
      "SELECT SUM(amount) as total FROM bills WHERE type = 'INCOME' AND timestamp >= ? AND timestamp < ?",
      [startTime, endTime],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<int> getTotalCount() async {
    final result = await _db.rawQuery('SELECT COUNT(*) as count FROM bills');
    return (result.first['count'] as int?) ?? 0;
  }

  Future<void> insertBill(Bill bill) async {
    await _db.insert(
      'bills',
      bill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateBill(Bill bill) async {
    await _db.update(
      'bills',
      bill.toMap(),
      where: 'id = ?',
      whereArgs: [bill.id],
    );
  }

  Future<void> deleteBill(String id) async {
    await _db.delete('bills', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteBillById(String id) async {
    await _db.delete('bills', where: 'id = ?', whereArgs: [id]);
  }
}

class AssetDao {
  final Database _db;

  AssetDao(this._db);

  Future<List<Asset>> getAllAssets() async {
    final maps = await _db.query('assets', orderBy: 'created_at DESC');
    return maps.map((m) => Asset.fromMap(m)).toList();
  }

  Stream<List<Asset>> watchAllAssets() {
    return _db.query('assets', orderBy: 'created_at DESC').asStream().map(
          (maps) => maps.map((m) => Asset.fromMap(m)).toList(),
        );
  }

  Future<double> getTotalAssets() async {
    final result = await _db.rawQuery('SELECT SUM(amount) as total FROM assets');
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Stream<double> watchTotalAssets() {
    return _db
        .rawQuery('SELECT SUM(amount) as total FROM assets')
        .asStream()
        .map((result) => (result.first['total'] as num?)?.toDouble() ?? 0.0);
  }

  Future<int> getAssetCount() async {
    final result = await _db.rawQuery('SELECT COUNT(*) as count FROM assets');
    return (result.first['count'] as int?) ?? 0;
  }

  Future<void> insertAsset(Asset asset) async {
    await _db.insert(
      'assets',
      asset.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateAsset(Asset asset) async {
    await _db.update(
      'assets',
      asset.toMap(),
      where: 'id = ?',
      whereArgs: [asset.id],
    );
  }

  Future<void> deleteAsset(String id) async {
    await _db.delete('assets', where: 'id = ?', whereArgs: [id]);
  }
}
