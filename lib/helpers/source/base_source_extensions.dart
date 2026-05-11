/// 基础源扩展方法
///
/// 对应原项目: io.legado.app.help.source.BaseSourceExtensions.kt
///
/// 提供源类型判断、JS 作用域获取等功能
library;

import '../../data/entities/book_source.dart';
import '../../data/entities/rss_source.dart';
import '../../constants/source_type.dart';
import '../../models/shared_js_scope.dart';

/// 基础源扩展类
class BaseSourceExtensions {
  /// 获取共享 JS 作用域
  ///
  /// 对应原项目: fun BaseSource.getShareScope(): Scriptable?
  ///
  /// [jsLib] JS 库名称
  /// 返回：共享 JS 作用域，如果不存在则返回 null
  static dynamic getShareScope(String? jsLib) {
    if (jsLib == null || jsLib.isEmpty) {
      return null;
    }

    try {
      // 使用同步方法获取作用域（对应原项目的 coroutineContext 参数）
      return SharedJsScope.getScopeSync(jsLib);
    } catch (e) {
      print('BaseSourceExtensions.getShareScope 失败: $e');
      return null;
    }
  }

  /// 获取源类型
  ///
  /// 对应原项目: fun BaseSource.getSourceType(): Int
  ///
  /// [source] 源对象（BookSource 或 RssSource）
  /// 返回：源类型常量（SourceType.book 或 SourceType.rss）
  static int getSourceType(dynamic source) {
    if (source is BookSource) {
      return SourceType.book;
    } else if (source is RssSource) {
      return SourceType.rss;
    } else {
      throw ArgumentError('unknown source type: ${source.runtimeType}');
    }
  }

  /// 获取源的键（唯一标识）
  ///
  /// 对应原项目: fun BaseSource.getKey(): String
  ///
  /// [source] 源对象
  /// 返回：源的键
  static String getKey(dynamic source) {
    if (source is BookSource) {
      return source.bookSourceUrl;
    } else if (source is RssSource) {
      return source.sourceUrl;
    } else {
      throw ArgumentError('unknown source type: ${source.runtimeType}');
    }
  }

  /// 获取源的标签（名称）
  ///
  /// 对应原项目: fun BaseSource.getTag(): String
  ///
  /// [source] 源对象
  /// 返回：源的标签/名称
  static String getTag(dynamic source) {
    if (source is BookSource) {
      return source.bookSourceName;
    } else if (source is RssSource) {
      return source.sourceName;
    } else {
      throw ArgumentError('unknown source type: ${source.runtimeType}');
    }
  }
}
