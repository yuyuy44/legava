/// 键盘辅助仓储 - 封装 KeyboardAssist 聚合的数据访问
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/keyboard_assists_dao.dart';
import 'package:legava_flutter/data/entities/keyboard_assist.dart';

/// 键盘辅助仓储
class KeyboardAssistsRepository {
  KeyboardAssistsRepository({KeyboardAssistsDao? dao})
    : _dao = dao ?? appDb.keyboardAssistsDao;

  final KeyboardAssistsDao _dao;

  /// 全部配置
  Future<List<KeyboardAssist>> all() => _dao.all;

  /// 订阅全部配置
  Stream<List<KeyboardAssist>> watchAll() => _dao.flowAll();

  /// 按类型查询
  Future<List<KeyboardAssist>> getByType(int type) => _dao.getByType(type);

  /// 订阅指定类型
  Stream<List<KeyboardAssist>> watchByType(int type) => _dao.flowByType(type);

  /// 当前最大序号
  Future<int> get maxSerialNo => _dao.maxSerialNo;

  /// 新增（支持单个 / 批量）
  Future<void> insert({
    KeyboardAssist? assist,
    List<KeyboardAssist>? assistList,
  }) => _dao.insertKeyboardAssist(assist: assist, assistList: assistList);

  /// 更新（支持单个 / 批量）
  Future<void> update({
    KeyboardAssist? assist,
    List<KeyboardAssist>? assistList,
  }) => _dao.updateKeyboardAssist(assist: assist, assistList: assistList);

  /// 删除（支持单个 / 批量）
  Future<void> remove({
    KeyboardAssist? assist,
    List<KeyboardAssist>? assistList,
  }) => _dao.deleteKeyboardAssist(assist: assist, assistList: assistList);
}
