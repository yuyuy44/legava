import 'package:sqflite/sqflite.dart';
import '../app_database.dart';
import '../entities/http_tts.dart';

/// HTTP TTS数据访问对象 - 对应原 Android 项目的 HttpTTSDao.kt
class HttpTTSDao {
  static final HttpTTSDao instance = HttpTTSDao._();
  HttpTTSDao._();

  final AppDatabase _dbHelper = AppDatabase.instance;

  /// 获取所有HTTP TTS配置（按名称排序）
  Future<List<HttpTTS>> getAll() async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'httpTTS',
      orderBy: 'name',
    );
    return List.generate(maps.length, (i) => HttpTTS.fromJson(maps[i]));
  }

  /// 获取HTTP TTS配置数量
  Future<int> getCount() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM httpTTS');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// 根据ID获取HTTP TTS配置
  Future<HttpTTS?> get(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'httpTTS',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return HttpTTS.fromJson(maps.first);
  }

  /// 根据ID获取名称
  Future<String?> getName(int id) async {
    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'httpTTS',
      columns: ['name'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first['name'] as String?;
  }

  /// 插入HTTP TTS配置
  Future<void> insert(HttpTTS httpTTS) async {
    final db = await _dbHelper.database;
    await db.insert(
      'httpTTS',
      httpTTS.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 批量插入HTTP TTS配置
  Future<void> insertAll(List<HttpTTS> httpTTSList) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final httpTTS in httpTTSList) {
      batch.insert(
        'httpTTS',
        httpTTS.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 更新HTTP TTS配置
  Future<void> update(HttpTTS httpTTS) async {
    final db = await _dbHelper.database;
    await db.update(
      'httpTTS',
      httpTTS.toJson(),
      where: 'id = ?',
      whereArgs: [httpTTS.id],
    );
  }

  /// 删除HTTP TTS配置
  Future<void> delete(int id) async {
    final db = await _dbHelper.database;
    await db.delete('httpTTS', where: 'id = ?', whereArgs: [id]);
  }

  /// 删除默认配置（id < 0）
  Future<void> deleteDefault() async {
    final db = await _dbHelper.database;
    await db.delete('httpTTS', where: 'id < 0');
  }
}
