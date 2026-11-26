/// 基础关联 Notifier - 对应原项目 BaseAssociationViewModel.kt (43行)
///
/// 功能：
/// - 提供基础的 JSON 导入功能
/// - 被所有 Import*Notifier 继承
library;

import 'dart:io';

import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRuleFile.typeValue

import '../../utils/json_extensions.dart'; // JsonExtensions

/// 基础关联 Notifier
///
/// 原为 `abstract class BaseAssociationViewModel<T> extends StateNotifier<T>`。
/// 注解式 Notifier 要求被标注的类 `extends _$Xxx`（单继承），无法再继承泛型基类，
/// 因此改为 mixin 由具体子类 `with` 混入。本基类不读写 `state`，故无需约束 `on`。
mixin BaseAssociationViewModel {
  /// 导入 JSON 文件
  ///
  /// 对应原项目: BaseAssociationViewModel.importJson() L15-46
  Future<void> importJson(Uri uri) async {
    final file = File.fromUri(uri);
    if (!await file.exists()) {
      throw Exception('文件不存在: ${uri.path}');
    }
    await importJsonText(await file.readAsString());
  }

  /// 直接导入已读取的 JSON 文本。
  ///
  /// 系统文件关联在 Android 上给的是 `content://` URI，不能 `File.fromUri`；
  /// 由调用方用 [AssociationImportHelper.importFromUri] 读好后走这里。
  Future<void> importJsonText(String rawJson) async {
    try {
      final json = rawJson.replaceFirst('\uFEFF', '').trim();

      // 解析 JSON（批量导入场景在 isolate 中解码大 JSON，避免阻塞 UI）
      final parsed = await JsonExtensions.decodeInIsolate(json);
      if (parsed == null) {
        throw Exception('JSON 格式错误');
      }

      // 判断是数组还是对象
      Map<String, dynamic> map;

      if (parsed is List) {
        // 如果是数组，取第一个元素
        if (parsed.isEmpty) {
          throw Exception('JSON 数组为空');
        }
        final firstAdapter = parsed[0];
        if (firstAdapter is Map<String, dynamic>) {
          map = firstAdapter;
        } else {
          throw Exception('JSON 数组元素不是对象');
        }
      } else if (parsed is Map<String, dynamic>) {
        map = parsed;
      } else {
        throw Exception('JSON 格式不支持');
      }

      // 根据 JSON 内容判断类型并分发
      final type = _detectImportType(map);
      if (type == null) {
        throw Exception('格式不对');
      }

      // 调用子类实现的回调方法
      await onImportSuccess(type, json);
    } catch (e) {
      await onImportError(e.toString());
      rethrow;
    }
  }

  /// 检测导入类型
  ///
  /// 对应原项目: BaseAssociationViewModel.importJson() L22-44
  String? _detectImportType(Map<String, dynamic> map) {
    // 本端 toJson() 用 snake_case，上游 Gson 用 camelCase；
    // 两种键名都必须认，否则自己导出的文件再从系统「打开方式」导入
    // 会被判成「格式不对」。
    bool has(String camel, String snake) =>
        map.containsKey(camel) || map.containsKey(snake);

    // 对应上游 jsonImportType() L29-66 的判定顺序，不能调换：
    // 批注规则与替换规则都含 pattern，靠 style/uuid 区分。
    if (map['type'] == HighlightRuleFile.typeValue) {
      return 'highlightRule';
    } else if (has('bookSourceUrl', 'book_source_url')) {
      return 'bookSource';
    } else if (has('sourceUrl', 'source_url')) {
      return 'rssSource';
    } else if (map.containsKey('pattern') &&
        map.containsKey('style') &&
        map.containsKey('uuid') &&
        !map.containsKey('replacement')) {
      return 'highlightRule';
    } else if (map.containsKey('pattern') &&
        (map.containsKey('style') || map.containsKey('uuid'))) {
      // 上游明确返回 null：风格不完整的批注规则不误判为替换规则
      return null;
    } else if (map.containsKey('pattern')) {
      return 'replaceRule';
    } else if (has('themeName', 'theme_name')) {
      return 'theme';
    } else if (has('showRule', 'show_rule')) {
      return 'dictRule';
    } else if (map.containsKey('name') &&
        (map.containsKey('rule') || map.containsKey('rulePattern'))) {
      return 'txtRule';
    } else if (map.containsKey('cron') && map.containsKey('script')) {
      return 'autoTask';
    } else if (map.containsKey('name') && map.containsKey('url')) {
      return 'httpTTS';
    } else if (map.containsKey('name') && map.containsKey('author')) {
      return 'bookshelf';
    } else {
      return null;
    }
  }

  /// 导入成功回调（子类必须实现）
  ///
  /// [type] 导入类型（bookSource/rssSource/replaceRule/theme/dictRule/txtRule/httpTTS）
  /// [json] JSON 字符串
  Future<void> onImportSuccess(String type, String json);

  /// 导入失败回调（子类可选实现）
  ///
  /// [error] 错误信息
  Future<void> onImportError(String error) async {
    // 默认实现：记录错误日志
    AppLog().put('ImportError:$error');
  }
}
