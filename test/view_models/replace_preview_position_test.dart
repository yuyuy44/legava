import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/entities/replace_preview.dart';

void main() {
  group('resolveReplacePreviewPosition', () {
    test('无替换时位置保持不变', () {
      const text = '第一章 开端\n正文内容在这里';
      final pos = resolveReplacePreviewPosition(
        sourceText: text,
        sourceTitleLength: 6,
        sourcePosition: 9,
        previewText: text,
        previewTitleLength: 6,
      );
      expect(pos, 9);
    });

    test('替换在触发位置**之前**增删字符时，锚点把位置推到正确处', () {
      // 源正文 "aaabbbccc"，触发位置在 "bbb" 开头（正文偏移 3）
      // 预览里 "aaa" 被替换成更长的 "aaaaaaaa"，"bbb" 整体后移
      const sourceText = 'TTTTaaabbbccc';
      const previewText = 'TTTTaaaaaaaabbbccc';

      final pos = resolveReplacePreviewPosition(
        sourceText: sourceText,
        sourceTitleLength: 4,
        sourcePosition: 4 + 3,
        previewText: previewText,
        previewTitleLength: 4,
      );
      // 锚点定位后，该位置应该是预览正文里 "bbb" 的起点
      expect(previewText.startsWith('bbb', pos), isTrue);
      expect(pos - 4, 8);
    });

    test('锚点找不到时回退到原位置（不越界）', () {
      const sourceText = 'TITLEaaaaaaaa';
      const previewText = 'TITLEzzzz'; // 完全不同
      final pos = resolveReplacePreviewPosition(
        sourceText: sourceText,
        sourceTitleLength: 5,
        sourcePosition: 5 + 4,
        previewText: previewText,
        previewTitleLength: 5,
      );
      // 回退后仍在预览正文长度内（正文长度 4）
      expect(pos - 5, lessThanOrEqualTo(4));
      expect(pos, greaterThanOrEqualTo(5));
    });

    test('标题长度不同也能正确换算', () {
      // 源标题 5 字符，预览标题 3 字符（标题本身被替换规则改短）
      final sourceText = 'ABCDEaaabbb';
      final previewText = 'ABCaaabbb';
      final pos = resolveReplacePreviewPosition(
        sourceText: sourceText,
        sourceTitleLength: 5,
        sourcePosition: 5 + 3, // 源正文偏移 3 = "bbb"
        previewText: previewText,
        previewTitleLength: 3,
      );
      expect(previewText.startsWith('bbb', pos), isTrue);
      expect(pos, 3 + 3);
    });
  });
}
