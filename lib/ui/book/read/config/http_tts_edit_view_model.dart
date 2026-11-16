import 'package:legava/generated/i18n_keys.dart';
import 'dart:convert';

import 'package:flutter/services.dart'; // Clipboard, VoidCallback
import 'package:legava/data/entities/http_tts.dart'; // HttpTTS
import 'package:legava/data/app_database.dart'; // _appDb
// ReadAloud
import 'package:legava/constants/event_bus.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'http_tts_edit_view_model.g.dart';

/// HTTP TTS 编辑 ViewModel - 对应原 Android 项目的 HttpTtsEditViewModel.kt
@Riverpod(keepAlive: true)
class HttpTtsEditViewModel extends _$HttpTtsEditViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  int? id;

  @override

  HttpTTS? build() => null;

  /// 初始化数据（对应原项目 Line 19-34）
  Future<void> initData(int? argumentId, {Function(HttpTTS)? onSuccess}) async {
    if (argumentId != null && argumentId != 0) {
      id = argumentId;
      final httpTTS = await _appDb.httpTTSDao.get(argumentId);
      if (httpTTS != null) {
        state = httpTTS;
        onSuccess?.call(httpTTS);
      }
    }
  }

  /// 保存 HTTP TTS（对应原项目 Line 36-44）
  Future<void> save(HttpTTS httpTTS, {VoidCallback? onSuccess}) async {
    id = httpTTS.id;
    await _appDb.httpTTSDao.insertHttpTTS(tts: httpTTS);

    // 如果当前使用的是这个 TTS 引擎，需要更新朗读类（对应原项目 ReadAloud.upReadAloudClass）
    // 通过 EventBus 通知朗读服务刷新引擎
    postEvent(EventBus.aloudState);

    onSuccess?.call();
  }

  /// 从剪贴板导入（对应原项目 Line 46-53）
  Future<void> importFromClip(
    Function(HttpTTS) onSuccess, {
    Function(String)? onError,
  }) async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        onError?.call(AppI18n.t('clipboard_empty'));
        return;
      }

      await importSource(text, onSuccess, onError: onError);
    } catch (e) {
      onError?.call(I18nFmt.readClipboardFailedArg(e));
    }
  }

  /// 从 JSON 字符串导入（对应原项目 Line 55-74）
  Future<void> importSource(
    String text,
    Function(HttpTTS) onSuccess, {
    Function(String)? onError,
  }) async {
    try {
      final trimmed = text.trim();

      HttpTTS? httpTTS;

      // 判断是否为 JSON 对象
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final jsonMap = jsonDecode(trimmed) as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(jsonMap);
        } catch (e) {
          throw Exception('JSON 对象解析失败: $e');
        }
      }
      // 判断是否为 JSON 数组
      else if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        try {
          final jsonList = jsonDecode(trimmed) as List<dynamic>;
          if (jsonList.isEmpty) {
            throw Exception('JSON 数组为空');
          }
          final firstItem = jsonList.first as Map<String, dynamic>;
          httpTTS = HttpTTS.fromJson(firstItem);
        } catch (e) {
          throw Exception('JSON 数组解析失败: $e');
        }
      }
      // 格式不对
      else {
        throw Exception('格式不对，必须是 JSON 对象或数组');
      }

      onSuccess.call(httpTTS);
    } catch (e) {
      onError?.call(e.toString());
    }
  }
}


