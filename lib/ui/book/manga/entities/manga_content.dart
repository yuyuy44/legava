/// 漫画内容 - 对应原 Android 项目的 MangaContent
class MangaContent {
  final int pos;
  final List<Object> items;
  final bool curFinish;
  final bool nextFinish;

  const MangaContent({
    required this.pos,
    required this.items,
    required this.curFinish,
    required this.nextFinish,
  });
}
