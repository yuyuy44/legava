import 'package:characters/characters.dart';

/// 长按选词边界（对应上游 `ReadView.kt` 的 `BreakIterator.getWordInstance()`）
///
/// 上游 `boundary.first()/next()` 以 UTF-16 字符为单位推进；本端此前用
/// `text.runes` 列表并按 rune 下标返回，与调用方按 `charData.length`
/// （UTF-16 code unit）累加的 cIndex 不是同一坐标系——遇到 emoji、
/// CJK 扩展区等代理对字符时选区会整体错位。
///
/// 这里用 `characters` 按**字形簇**遍历（emoji 组合、ZWJ 序列不会被切开），
/// 同时把每簇的 UTF-16 长度累加成调用方使用的索引空间。
(int start, int end) findWordBoundary(String text, int position) {
  if (text.isEmpty) return (0, 0);
  if (position < 0) return (0, 0);
  if (position >= text.length) return (text.length, text.length);

  final clusters = <({int start, int end, String text})>[];
  var offset = 0;
  for (final char in text.characters) {
    clusters.add((start: offset, end: offset + char.length, text: char));
    offset += char.length;
  }

  final index = clusters.indexWhere(
    (c) => position >= c.start && position < c.end,
  );
  if (index < 0) return (position, position + 1);

  final char = clusters[index].text;
  // CJK 取单字（与上游 BreakIterator 的中文分词口径一致）
  if (_isCJKChar(char)) {
    return (clusters[index].start, clusters[index].end);
  }

  if (_isWordCharacter(char)) {
    var start = index;
    while (start > 0 && _isWordCharacter(clusters[start - 1].text)) {
      start--;
    }
    var end = index + 1;
    while (end < clusters.length && _isWordCharacter(clusters[end].text)) {
      end++;
    }
    return (clusters[start].start, clusters[end - 1].end);
  }

  // 标点、emoji 等独立成簇，整体选中而不切开
  return (clusters[index].start, clusters[index].end);
}

bool _isCJKChar(String char) {
  if (char.isEmpty) return false;
  final codeUnit = char.codeUnitAt(0);
  return (codeUnit >= 0x4E00 && codeUnit <= 0x9FFF) ||
      (codeUnit >= 0x3400 && codeUnit <= 0x4DBF) ||
      (codeUnit >= 0x20000 && codeUnit <= 0x2A6DF) ||
      (codeUnit >= 0x2A700 && codeUnit <= 0x2B73F) ||
      (codeUnit >= 0xF900 && codeUnit <= 0xFAFF) ||
      (codeUnit >= 0x2F800 && codeUnit <= 0x2FA1F) ||
      (codeUnit >= 0x3000 && codeUnit <= 0x303F) ||
      (codeUnit >= 0xFF00 && codeUnit <= 0xFFEF) ||
      (codeUnit >= 0x3040 && codeUnit <= 0x309F) ||
      (codeUnit >= 0x30A0 && codeUnit <= 0x30FF) ||
      (codeUnit >= 0xAC00 && codeUnit <= 0xD7AF);
}

bool _isWordCharacter(String char) {
  if (char.isEmpty) return false;
  final codeUnit = char.codeUnitAt(0);
  return (codeUnit >= 65 && codeUnit <= 90) ||
      (codeUnit >= 97 && codeUnit <= 122) ||
      (codeUnit >= 48 && codeUnit <= 57) ||
      codeUnit == 0x5F;
}
