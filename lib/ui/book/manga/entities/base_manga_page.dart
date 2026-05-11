/// 漫画页面基础接口 - 对应原 Android 项目的 BaseMangaPage
abstract class BaseMangaPage {
  final int chapterIndex; // 总章节位置
  final int index; // 当前章节位置

  const BaseMangaPage({required this.chapterIndex, required this.index});

  /// 获取图片URL（子类必须实现）
  String get imageUrl;
}
