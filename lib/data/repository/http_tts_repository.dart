/// HTTP TTS 仓储 - 封装 HttpTTS 聚合的数据访问
///
/// 与其余仓储保持一致的约定：流方法 `watchXxx`、一次性方法为普通方法、
/// 不吞异常。
library;

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/dao/http_tts_dao.dart';
import 'package:legava_flutter/data/entities/http_tts.dart';

/// HTTP TTS 仓储
class HttpTtsRepository {
  HttpTtsRepository({HttpTTSDao? dao}) : _dao = dao ?? appDb.httpTTSDao;

  final HttpTTSDao _dao;

  // ==================== 查询 ====================

  /// 全部 TTS 引擎
  Future<List<HttpTTS>> all() => _dao.all;

  /// 订阅全部 TTS 引擎
  Stream<List<HttpTTS>> watchAll() => _dao.flowAll();

  /// 引擎数量
  Future<int> count() => _dao.count;

  /// 按 ID 查询
  Future<HttpTTS?> findById(int id) => _dao.get(id);

  /// 按 ID 查询名称
  Future<String?> getName(int id) => _dao.getName(id);

  // ==================== 写入 ====================

  /// 新增（支持单个 / 批量）
  Future<void> insert({HttpTTS? tts, List<HttpTTS>? ttsList}) =>
      _dao.insertHttpTTS(tts: tts, ttsList: ttsList);

  /// 更新（支持单个 / 批量）
  Future<void> update({HttpTTS? tts, List<HttpTTS>? ttsList}) =>
      _dao.updateHttpTTS(tts: tts, ttsList: ttsList);

  /// 删除（支持单个 / 批量）
  Future<void> remove({HttpTTS? tts, List<HttpTTS>? ttsList}) =>
      _dao.deleteHttpTTS(tts: tts, ttsList: ttsList);

  /// 清空默认引擎
  Future<void> deleteDefault() => _dao.deleteDefault();
}
