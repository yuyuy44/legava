import 'base_manga_page.dart';

/// 阅读器加载状态 - 对应原 Android 项目的 ReaderLoading
class ReaderLoading extends BaseMangaPage {
  final String? mMessage;
  final bool isVolume;

  const ReaderLoading({
    super.chapterIndex = 0,
    super.index = 0,
    this.mMessage,
    this.isVolume = false,
  });

  @override
  String get imageUrl => ''; // 加载状态没有图片URL
}
