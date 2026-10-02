import 'package:legava/view_models/read/page/entities/text_chapter.dart';

/// 数据源接口 - 对应原 Android 项目的 DataSource.kt
///
/// 提供章节内容数据的抽象接口
abstract class DataSource {
  /// 当前页面索引
  int get pageIndex;

  /// 设置页面索引（扩展方法，用于页面跳转）
  void setPageIndex(int index);

  /// 当前章节
  TextChapter? get currentChapter;

  /// 下一章
  TextChapter? get nextChapter;

  /// 上一章
  TextChapter? get prevChapter;

  /// 错误消息（扩展方法）
  String? get msg;

  /// 是否滚动模式
  bool get isScroll;

  /// 是否有下一章
  bool hasNextChapter();

  /// 是否有上一章
  bool hasPrevChapter();

  /// 移动到下一章（扩展方法）
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  });

  /// 移动到上一章（扩展方法）
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  });

  /// 更新内容
  void upContent({required bool resetPageOffset});
}
