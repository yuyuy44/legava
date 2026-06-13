/// Drift 数据库测试辅助工具
///
/// 提供内存数据库实例，用于 DAO 单元测试
library;

import 'package:drift/native.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/app_database_schema.dart';

/// 创建内存数据库用于测试
///
/// 每次调用创建新的内存数据库，测试之间互不影响
AppDatabase createTestDatabase() {
  final db = NativeDatabase.memory();
  return AppDatabase(db);
}
