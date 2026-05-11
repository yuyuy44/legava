import 'dart:convert'; // jsonEncode, jsonDecode

import 'controller/book_controller.dart'; // BookController
import 'controller/book_source_controller.dart'; // BookSourceController
import 'controller/rss_source_controller.dart'; // RssSourceController

/// 阅读器内容提供者（对应原项目 api/ReaderProvider.kt）
///
/// **重要说明**：这是 Android 平台特定的 ContentProvider 实现的跨平台封装。
///
/// 原项目位置：io.legado.app.api.ReaderProvider (Line 1-164)
///
/// ## 原项目功能
///
/// ReaderProvider 是一个 Android ContentProvider，用于向其他 Android 应用暴露阅读数据：
/// - 书源管理（增删查）
/// - RSS 源管理（增删查）
/// - 书籍管理（保存、获取书架、刷新目录、获取章节列表/正文/封面）
/// - 保存阅读进度
///
/// ## Flutter 跨平台实现方案
///
/// 由于 Flutter 是跨平台框架，ContentProvider 是 Android 特有的概念，
/// 在 iOS 和 Windows 上不存在对应的机制。因此采用 **HTTP API 封装层** 方案：
///
/// ### 实现方案：HTTP API 封装层（推荐）
///
/// 通过本地 HTTP 服务器暴露 API 接口，本类提供便捷的静态方法调用：
/// - 内部直接调用已实现的 Controller 方法
/// - 返回 JSON 字符串格式的数据（与原项目 SimpleCursor 一致）
/// - 支持所有平台（iOS、Android、Windows、macOS、Linux）
///
/// **优势**：
/// - ✅ 跨平台支持（无需原生代码）
/// - ✅ 与原项目 API 完全对齐
/// - ✅ 易于调试和测试
/// - ✅ 可被任何 HTTP 客户端访问
///
/// **已实现**：见 [lib/api/controller/](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/controller/)
///
/// ## 与原项目的映射关系
///
/// | 原项目 URI | 请求类型 | Controller 方法 | ReaderProvider 方法 |
/// |-----------|---------|----------------|--------------------|
/// | `bookSource/insert` | INSERT | BookSourceController.saveSource | saveBookSource |
/// | `bookSources/insert` | INSERT | BookSourceController.saveSources | saveBookSources |
/// | `bookSources/delete` | DELETE | BookSourceController.deleteSources | deleteBookSources |
/// | `bookSource/query` | QUERY | BookSourceController.getSource | queryBookSource |
/// | `bookSources/query` | QUERY | BookSourceController.sources | queryBookSources |
/// | `rssSource/insert` | INSERT | RssSourceController.saveSource | saveRssSource |
/// | `rssSources/insert` | INSERT | RssSourceController.saveSources | saveRssSources |
/// | `rssSources/delete` | DELETE | RssSourceController.deleteSources | deleteRssSources |
/// | `rssSource/query` | QUERY | RssSourceController.getSource | queryRssSource |
/// | `rssSources/query` | QUERY | RssSourceController.sources | queryRssSources |
/// | `book/insert` | INSERT | BookController.saveBook | saveBook |
/// | `books/query` | QUERY | BookController.bookshelf | queryBookshelf |
/// | `book/refreshToc/query` | QUERY | BookController.refreshToc | refreshToc |
/// | `book/chapter/query` | QUERY | BookController.getChapterList | queryChapterList |
/// | `book/content/query` | QUERY | BookController.getBookContent | queryBookContent |
/// | `book/cover/query` | QUERY | BookController.getCover | queryBookCover |
/// | `book/progress/insert` | INSERT | BookController.saveBookProgress | saveBookProgress |
///
/// ## 参考实现
///
/// - Android 原生实现：[ReaderProvider.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/api/ReaderProvider.kt)
/// - Flutter HTTP API：[lib/api/controller/](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/controller/)
/// - Web Service：[lib/services/web_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/web_service.dart)
class ReaderProvider {
  /// 私有构造函数，防止实例化
  ReaderProvider._();

  /// 初始化 ReaderProvider
  ///
  /// 对应原项目 Line 53-58: onCreate()
  ///
  /// **注意**：Flutter 中不需要显式初始化，HTTP API 由 WebService 启动时自动注册
  static Future<void> initialize() async {
    // HTTP API 已由 WebService 启动时自动注册
    // 此处仅保留方法签名以保持 API 一致性
    print('ReaderProvider 已就绪，使用 HTTP API: http://localhost:1122/api/');
  }

  // ==================== 书源管理 ====================

  /// 保存单个书源（对应原项目 Line 82-84: SaveBookSource）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 格式的书源数据
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  ///
  /// **示例**：
  /// ```dart
  /// await ReaderProvider.saveBookSource('{"bookSourceUrl": "...", ...}');
  /// ```
  static Future<void> saveBookSource(String jsonData) async {
    final result = await BookSourceController.saveSource(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 批量保存书源（对应原项目 Line 86-88: SaveBookSources）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 数组格式的书源数据列表
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  ///
  /// **示例**：
  /// ```dart
  /// await ReaderProvider.saveBookSources('[{...}, {...}]');
  /// ```
  static Future<void> saveBookSources(String jsonData) async {
    final result = await BookSourceController.saveSources(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 批量删除书源（对应原项目 Line 67: DeleteBookSources）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 数组格式的书源 URL 列表
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  ///
  /// **示例**：
  /// ```dart
  /// await ReaderProvider.deleteBookSources('["url1", "url2"]');
  /// ```
  static Future<void> deleteBookSources(String jsonData) async {
    final result = await BookSourceController.deleteSources(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 查询单个书源（对应原项目 Line 129: GetBookSource）
  ///
  /// **参数**：
  /// - `url`: 书源 URL（可选）
  ///
  /// **返回**：JSON 格式的书源数据，未找到时返回 null
  ///
  /// **示例**：
  /// ```dart
  /// final source = await ReaderProvider.queryBookSource(url: 'https://example.com');
  /// ```
  static Future<String?> queryBookSource({String? url}) async {
    final parameters = <String, List<String>>{};
    if (url != null && url.isNotEmpty) {
      parameters['url'] = [url];
    }

    final result = await BookSourceController.getSource(parameters);
    if (!result.isSuccess) {
      return null; // 未找到时返回 null
    }

    return jsonEncode(result.data);
  }

  /// 查询所有书源（对应原项目 Line 130: GetBookSources）
  ///
  /// **返回**：JSON 数组格式的书源列表
  ///
  /// **示例**：
  /// ```dart
  /// final sources = await ReaderProvider.queryBookSources();
  /// ```
  static Future<String?> queryBookSources() async {
    final result = await BookSourceController.sources;
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  // ==================== RSS 源管理 ====================

  /// 保存单个 RSS 源（对应原项目 Line 90-92: SaveRssSource）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 格式的 RSS 源数据
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  static Future<void> saveRssSource(String jsonData) async {
    final result = await RssSourceController.saveSource(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 批量保存 RSS 源（对应原项目 Line 94-96: SaveRssSources）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 数组格式的 RSS 源数据列表
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  static Future<void> saveRssSources(String jsonData) async {
    final result = await RssSourceController.saveSources(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 批量删除 RSS 源（对应原项目 Line 68: DeleteRssSources）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 数组格式的 RSS 源 URL 列表
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  static Future<void> deleteRssSources(String jsonData) async {
    final result = await RssSourceController.deleteSources(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 查询单个 RSS 源（对应原项目 Line 131: GetRssSource）
  ///
  /// **参数**：
  /// - `url`: RSS 源 URL（可选）
  ///
  /// **返回**：JSON 格式的 RSS 源数据，未找到时返回 null
  static Future<String?> queryRssSource({String? url}) async {
    final parameters = <String, List<String>>{};
    if (url != null && url.isNotEmpty) {
      parameters['url'] = [url];
    }

    final result = await RssSourceController.getSource(parameters);
    if (!result.isSuccess) {
      return null; // 未找到时返回 null
    }

    return jsonEncode(result.data);
  }

  /// 查询所有 RSS 源（对应原项目 Line 132: GetRssSources）
  ///
  /// **返回**：JSON 数组格式的 RSS 源列表
  static Future<String?> queryRssSources() async {
    final result = await RssSourceController.sources;
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  // ==================== 书籍管理 ====================

  /// 保存书籍（对应原项目 Line 98-100: SaveBook）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 格式的书籍数据
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  ///
  /// **示例**：
  /// ```dart
  /// await ReaderProvider.saveBook('{"name": "...", "author": "...", ...}');
  /// ```
  static Future<void> saveBook(String jsonData) async {
    final result = await BookController.saveBook(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }

  /// 查询书架（对应原项目 Line 133: GetBookshelf）
  ///
  /// **返回**：JSON 数组格式的书籍列表
  ///
  /// **示例**：
  /// ```dart
  /// final bookshelf = await ReaderProvider.queryBookshelf();
  /// ```
  static Future<String?> queryBookshelf() async {
    final result = await BookController.bookshelf;
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  /// 刷新目录（对应原项目 Line 135: RefreshToc）
  ///
  /// **参数**：
  /// - `url`: 书籍 URL
  ///
  /// **返回**：JSON 数组格式的章节列表
  ///
  /// **示例**：
  /// ```dart
  /// final chapters = await ReaderProvider.refreshToc(url: 'https://example.com/book');
  /// ```
  static Future<String?> refreshToc({required String url}) async {
    final parameters = {
      'url': [url],
    };
    final result = await BookController.refreshToc(parameters);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }

    return jsonEncode(result.data);
  }

  /// 查询章节列表（对应原项目 Line 136: GetChapterList）
  ///
  /// **参数**：
  /// - `url`: 书籍 URL
  ///
  /// **返回**：JSON 数组格式的章节列表
  ///
  /// **示例**：
  /// ```dart
  /// final chapters = await ReaderProvider.queryChapterList(url: 'https://example.com/book');
  /// ```
  static Future<String?> queryChapterList({required String url}) async {
    final parameters = {
      'url': [url],
    };
    final result = await BookController.getChapterList(parameters);
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  /// 查询正文内容（对应原项目 Line 134: GetBookContent）
  ///
  /// **参数**：
  /// - `url`: 书籍 URL
  /// - `index`: 章节索引
  ///
  /// **返回**：JSON 格式的正文内容
  ///
  /// **示例**：
  /// ```dart
  /// final content = await ReaderProvider.queryBookContent(
  ///   url: 'https://example.com/book',
  ///   index: 0,
  /// );
  /// ```
  static Future<String?> queryBookContent({
    required String url,
    required int index,
  }) async {
    final parameters = {
      'url': [url],
      'index': [index.toString()],
    };
    final result = await BookController.getBookContent(parameters);
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  /// 查询封面图片（对应原项目 Line 137: GetBookCover）
  ///
  /// **参数**：
  /// - `path`: 封面路径
  ///
  /// **返回**：JSON 格式的封面路径或数据
  ///
  /// **示例**：
  /// ```dart
  /// final cover = await ReaderProvider.queryBookCover(path: '/path/to/cover.jpg');
  /// ```
  static Future<String?> queryBookCover({required String path}) async {
    final parameters = {
      'path': [path],
    };
    final result = BookController.getCover(parameters);
    if (!result.isSuccess) {
      return null;
    }

    return jsonEncode(result.data);
  }

  /// 保存阅读进度（对应原项目 Line 102-104: SaveBookProgress）
  ///
  /// **参数**：
  /// - `jsonData`: JSON 格式的阅读进度数据
  ///
  /// **返回**：无（成功时无返回值，失败时抛出异常）
  ///
  /// **示例**：
  /// ```dart
  /// await ReaderProvider.saveBookProgress('{"name": "...", "durChapterIndex": 5, ...}');
  /// ```
  static Future<void> saveBookProgress(String jsonData) async {
    final result = await BookController.saveBookProgress(jsonData);
    if (!result.isSuccess) {
      throw Exception(result.errorMsg);
    }
  }
}
