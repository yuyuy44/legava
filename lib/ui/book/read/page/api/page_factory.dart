import 'data_source.dart';

/// 页面工厂接口 - 对应原 Android 项目的 PageFactory.kt
///
/// 提供页面导航和管理的抽象接口
abstract class PageFactory<DATA> {
  final DataSource dataSource;

  PageFactory(this.dataSource);

  /// 移动到第一页
  void moveToFirst();

  /// 移动到最后一页
  void moveToLast();

  /// 移动到下一页
  bool moveToNext({bool upContent = true});

  /// 移动到上一页
  bool moveToPrev({bool upContent = true});

  /// 下一页
  DATA get nextPage;

  /// 上一页
  DATA get prevPage;

  /// 当前页
  DATA get curPage;

  /// 下下页（预加载）
  DATA get nextPlusPage;

  /// 是否有下一页
  bool hasNext();

  /// 是否有上一页
  bool hasPrev();

  /// 是否有下下页
  bool hasNextPlus();
}
