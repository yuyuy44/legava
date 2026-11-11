import 'package:legava/view_models/read/page/entities/column/image_column.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';

/// 段落阅读项 - 对应原项目 ParagraphItem.kt
///
/// 上游在排版时通过 `ParagraphItems` 侧通道收集完整段落，使读屏焦点不受
/// 分页边界影响。本端排版结果 `TextChapter.pages` 已保存全部行及其
/// `chapterPosition`／`paragraphNum`，因此直接从排版结果重建即可，不必侵入
/// 排版器：同一段落跨页的行仍会合并成一个 [ParagraphItem]。
class ParagraphItem {
  /// 稳定 id，用于位置恢复与朗读跟随
  final String id;

  /// 完整段落文本（图片项为空串）
  final String text;

  /// 图片地址，非 null 表示这是独立图片焦点
  final String? imageSrc;

  /// 图片自带点击链接（对应上游 ImageColumn.click）
  final String? imageClick;

  /// 该项在章节字符串中的起始位置（对应上游 chapterPosition）
  final int chapterPosition;

  /// 计算阅读进度用的位置（对应上游 progressPosition）
  ///
  /// 图片项沿用其后第一个文本项的位置，避免图片使进度倒退。
  final int progressPosition;

  /// 是否是标题（读屏会标记为 heading）
  final bool isTitle;

  const ParagraphItem({
    required this.id,
    required this.text,
    this.imageSrc,
    this.imageClick,
    required this.chapterPosition,
    int? progressPosition,
    this.isTitle = false,
  }) : progressPosition = progressPosition ?? chapterPosition;

  bool get isImage => imageSrc != null;

  ParagraphItem copyWith({int? progressPosition}) => ParagraphItem(
    id: id,
    text: text,
    imageSrc: imageSrc,
    imageClick: imageClick,
    chapterPosition: chapterPosition,
    progressPosition: progressPosition ?? this.progressPosition,
    isTitle: isTitle,
  );
}

/// 把排版后的章节转换成段落阅读项列表
///
/// 阅读顺序与上游 `ParagraphItems.build()` 一致：标题、正文、图片按排版行序
/// 输出；同 `paragraphNum` 的行（含跨页）合并为一段；图片行单独成项。
List<ParagraphItem> buildParagraphItems(TextChapter chapter) {
  final items = <ParagraphItem>[];
  final buffer = StringBuffer();
  int? currentStart;
  int? currentParagraphNum;
  bool currentIsTitle = false;
  var sequence = 0;

  void flush() {
    final text = buffer.toString();
    buffer.clear();
    if (text.trim().isEmpty) {
      currentStart = null;
      return;
    }
    items.add(
      ParagraphItem(
        id: 'text:${sequence++}',
        text: text,
        chapterPosition: currentStart ?? 0,
        isTitle: currentIsTitle,
      ),
    );
    currentStart = null;
  }

  for (final page in chapter.pages) {
    for (final line in page.lines) {
      ImageColumn? imageColumn;
      for (final column in line.columns) {
        if (column is ImageColumn) {
          imageColumn = column;
          break;
        }
      }

      if (imageColumn != null) {
        flush();
        currentParagraphNum = null;
        items.add(
          ParagraphItem(
            id: 'image:${sequence++}',
            text: '',
            imageSrc: imageColumn.src,
            imageClick: imageColumn.click,
            chapterPosition: line.chapterPosition,
            isTitle: line.isTitle,
          ),
        );
        continue;
      }

      final paragraphNum = line.paragraphNum;
      final isTitle = line.isTitle;
      if (buffer.isNotEmpty &&
          (paragraphNum != currentParagraphNum || isTitle != currentIsTitle)) {
        flush();
      }
      currentParagraphNum = paragraphNum;
      currentIsTitle = isTitle;
      currentStart ??= line.chapterPosition;
      buffer.write(line.text);
    }
  }
  flush();

  if (items.isEmpty) return items;

  // 对应上游 ParagraphItems.build() 的倒序修正：
  // 图片的进度位置取其后第一个文本项的位置，末段用章节末尾。
  // 对应上游 textPages.last().lines.first().chapterPosition + page.charSize
  final chapterEnd = chapter.lastReadLength + (chapter.lastPage?.charSize ?? 0);
  var nextTextPosition = chapterEnd;
  for (var index = items.length - 1; index >= 0; index--) {
    final item = items[index];
    if (!item.isImage) {
      nextTextPosition = item.chapterPosition;
    } else if (item.chapterPosition != nextTextPosition) {
      items[index] = item.copyWith(progressPosition: nextTextPosition);
    }
  }
  return items;
}

/// 段落位置换算 - 对应原项目 ParagraphPosition.kt
class ParagraphPosition {
  ParagraphPosition._();

  /// 把章节字符位置换算成段落项下标
  ///
  /// 与上游一致：先找覆盖该位置的文本段，再找精确匹配的图片，
  /// 最后回退到「位置之前最靠后的起始点」。
  static int findItemIndex(List<ParagraphItem> items, int legacyPosition) {
    if (items.isEmpty) return -1;
    final position = legacyPosition < 0 ? 0 : legacyPosition;

    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      if (item.isImage) continue;
      if (position >= item.chapterPosition &&
          position < item.chapterPosition + item.text.length) {
        return index;
      }
    }

    for (var index = 0; index < items.length; index++) {
      final item = items[index];
      if (item.isImage && item.chapterPosition == position) return index;
    }

    var precedingIndex = 0;
    var precedingPosition = -1;
    var found = false;
    for (var index = 0; index < items.length; index++) {
      final start = items[index].chapterPosition;
      if (start <= position && (!found || start > precedingPosition)) {
        precedingPosition = start;
        precedingIndex = index;
        found = true;
      }
    }
    return found ? precedingIndex : 0;
  }

  /// 沿用分页阅读的百分比（含其取整与 99.9% 封顶规则）
  static String readProgress(TextChapter chapter, ParagraphItem item) {
    return chapter.getPageByReadPos(item.progressPosition)?.readProgress ??
        '0.0%';
  }
}
