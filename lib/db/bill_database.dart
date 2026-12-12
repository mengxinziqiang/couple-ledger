import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/bill.dart';

/// 本地账本数据库（SQLite）。
/// 每台手机各存一份，同步时只是把对方的账单合并进来，不会上传公网。
class BillDatabase {
  static final BillDatabase _instance = BillDatabase._internal();
  factory BillDatabase() => _instance;
  BillDatabase._internal();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = join(dir, 'couple_ledger.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE bills (
            id TEXT PRIMARY KEY,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            date INTEGER NOT NULL,
            ownerKey TEXT NOT NULL,
            ownerAvatar TEXT NOT NULL DEFAULT '🙂',
            createdAt INTEGER NOT NULL,
            updatedAt INTEGER NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
      // v1 老用户升级：加一列头像，默认值笑脸，历史账单不丢。
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
              "ALTER TABLE bills ADD COLUMN ownerAvatar TEXT NOT NULL DEFAULT '🙂'");
        }
      },
    );
  }

  /// 界面用：只取未删除的账单，按日期倒序。
  Future<List<Bill>> getBills() async {
    final db = await database;
    final rows = await db.query('bills', where: 'deleted = 0', orderBy: 'date DESC');
    return rows.map(Bill.fromMap).toList();
  }

  /// 同步用：包含已删除的墓碑记录，否则删除会被对方同步时“复活”。
  Future<List<Bill>> getAllForSync() async {
    final db = await database;
    final rows = await db.query('bills');
    return rows.map(Bill.fromMap).toList();
  }

  /// 新增或按 id 覆盖一条账单。
  Future<void> upsert(Bill bill) async {
    final db = await database;
    await db.insert('bills', bill.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
