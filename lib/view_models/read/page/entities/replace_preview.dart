import 'text_chapter.dart';

/// 替换预览（对应原项目 `ReadBook.ReplacePreview`）
///
/// 阅读界面双指长按时生成：用当前章节的**原始内容**重新走一遍替换流程
/// 并排版，得到 [previewChapter]，与已经排好版的 [sourceChapter] 对比展示。
class ReplacePreview {
  const ReplacePreview({
    required this.sourceChapter,
    required this.previewChapter,
    required this.sourcePosition,
    required this.sourceProgressPosition,
    required this.chapterPosition,
    required this.bookUrl,
    required this.chapterIndex,
  });

  /// 当前正在阅读的章节（已应用当时的替换规则）
  final TextChapter sourceChapter;

  /// 用当前替换规则重新生成的章节
  final TextChapter previewChapter;

  /// 触发预览时在原文中的字符偏移
  final int sourcePosition;

  /// 触发时的阅读进度位置（判断是否仍是同一次预览）
  final int sourceProgressPosition;

  /// 在预览章节中的对应位置
  final int chapterPosition;

  final String bookUrl;
  final int chapterIndex;
}

/// 锚点文本长度（对应原项目 `REFRESH_POSITION_ANCHOR_LENGTH = 64`）
const int refreshPositionAnchorLength = 64;

/// 把「原文中的字符偏移」映射到「替换后文本中的位置」
///
/// 对应原项目 `resolveReplacePreviewPosition`。
///
/// 用法：预览打开时要定位到读者正在看的位置。替换规则会增删字符，
/// 所以**不能**按比例映射——原项目用锚点文本（触发位置后的一段）
/// 在预览文本里定位，本实现沿用同样的策略。
int resolveReplacePreviewPosition({
  required String sourceText,
  required int sourceTitleLength,
  required int sourcePosition,
  required String previewText,
  required int previewTitleLength,
}) {
  final sourceTitle = sourceTitleLength < 0 ? 0 : sourceTitleLength;
  final previewTitle = previewTitleLength < 0 ? 0 : previewTitleLength;
  final sourceBody = sourceText.length > sourceTitle
      ? sourceText.substring(sourceTitle)
      : '';
  final previewBody = previewText.length > previewTitle
      ? previewText.substring(previewTitle)
      : '';

  final rawBodyPosition = sourcePosition - sourceTitle;
  final sourceBodyPosition = rawBodyPosition.clamp(0, sourceBody.length);

  final anchorEnd = sourceBodyPosition + refreshPositionAnchorLength;
  final anchor = sourceBody.substring(
    sourceBodyPosition,
    anchorEnd > sourceBody.length ? sourceBody.length : anchorEnd,
  );

  final previewBodyPosition = anchor.isEmpty
      ? sourceBodyPosition.clamp(0, previewBody.length)
      : _jumpPos(previewBody, sourceBodyPosition, anchor);

  return previewTitle + previewBodyPosition;
}

/// 用锚点文本在预览文本中定位（对应原项目 `HighlightAnchor.jumpPos`）
///
/// 依次尝试：原位置是否就匹配 → 原位置之后 → 原位置之前。
/// 都找不到就回退到原位置（截断到长度内），保证返回值可用。
int _jumpPos(String previewBody, int sourceBodyPosition, String anchor) {
  final start = sourceBodyPosition.clamp(0, previewBody.length);

  // 1. 替换可能没影响到这一段：原位置直接就是锚点开头
  if (start + anchor.length <= previewBody.length &&
      previewBody.startsWith(anchor, start)) {
    return start;
  }
  // 2. 从原位置往后找
  final after = previewBody.indexOf(anchor, start);
  if (after >= 0) return after;
  // 3. 从原位置往前找
  final before = previewBody.lastIndexOf(anchor, start);
  if (before >= 0) return before;
  // 4. 找不到（整段被替换掉了）：回退到原位置
  return start;
}
