import 'base_manga_page.dart';

/// 漫画页面 - 对应原 Android 项目的 MangaPage
class MangaPage extends BaseMangaPage {
  final int chapterSize; // 总章节数量
  final String mImageUrl; // 当前URL
  int imageCount; // 当前章节内容总数
  final String mChapterName; // 章节名称

  MangaPage({
    super.chapterIndex = 0,
    required this.chapterSize,
    this.mImageUrl = '',
    super.index = 0,
    this.imageCount = 0,
    this.mChapterName = '',
  });

  @override
  String get imageUrl => mImageUrl;
}
