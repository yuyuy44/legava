/// 弹幕解析 - 对应原项目 help/gsyVideo/BiliDanmukuParser.kt
///
/// 上游把书源「副文」解析结果存到 `chapter.variableMap['danmaku']`
/// （见 model/webBook/BookContent.kt），格式就是 B 站的 XML：
///
/// ```xml
/// <i>
///   <d p="12.345,1,25,16777215,1700000000,0,abc,123">弹幕内容</d>
/// </i>
/// ```
///
/// `p` 的字段顺序：`出现时间(秒),模式,字号,颜色(十进制RGB),时间戳,弹幕池,用户,行号`
/// - 模式 1~3：滚动（右→左）
/// - 模式 4：底部固定
/// - 模式 5：顶部固定
///
/// 另外兼容一种更简单的 JSON 数组格式（部分书源会给）：
/// `[{"time":12.3,"text":"...","color":16777215,"mode":1}]`
library;

import 'dart:convert';

/// 单条弹幕
class DanmakuItem {
  const DanmakuItem({
    required this.time,
    required this.text,
    this.mode = 1,
    this.color = 0xFFFFFF,
    this.fontSize = 25,
  });

  /// 出现时间（视频内秒数）
  final double time;

  /// 文本
  final String text;

  /// 1~3 滚动，4 底部，5 顶部
  final int mode;

  /// RGB 颜色（0xRRGGBB）
  final int color;

  /// 字号（上游 B 站弹幕的 size 字段，仅作参考）
  final int fontSize;

  bool get isScroll => mode >= 1 && mode <= 3;
  bool get isBottom => mode == 4;
  bool get isTop => mode == 5;
}

/// 弹幕解析器（纯函数，便于单测）
class DanmakuParser {
  const DanmakuParser._();

  /// 解析弹幕文本：优先按 B 站 XML，其次按 JSON 数组
  ///
  /// 返回按 [DanmakuItem.time] 升序的列表；无法识别时返回空列表。
  static List<DanmakuItem> parse(String? source) {
    if (source == null) return const [];
    final text = source.trim();
    if (text.isEmpty) return const [];

    final xmlResult = _parseXml(text);
    if (xmlResult.isNotEmpty) return _sorted(xmlResult);

    final jsonResult = _parseJson(text);
    if (jsonResult.isNotEmpty) return _sorted(jsonResult);

    return const [];
  }

  static List<DanmakuItem> _sorted(List<DanmakuItem> items) {
    items.sort((a, b) => a.time.compareTo(b.time));
    return items;
  }

  /// B 站 XML：`<d p="time,mode,size,color,...">text</d>`
  static List<DanmakuItem> _parseXml(String xml) {
    final items = <DanmakuItem>[];
    final reg = RegExp(
      r'<d\s+p="([^"]*)"[^>]*>([\s\S]*?)</d>',
      caseSensitive: false,
    );
    for (final match in reg.allMatches(xml)) {
      final p = match.group(1) ?? '';
      final rawText = match.group(2) ?? '';
      final parts = p.split(',');
      if (parts.length < 4) continue;
      final time = double.tryParse(parts[0].trim());
      if (time == null) continue;
      items.add(
        DanmakuItem(
          time: time,
          mode: int.tryParse(parts[1].trim()) ?? 1,
          fontSize: int.tryParse(parts[2].trim()) ?? 25,
          color: int.tryParse(parts[3].trim()) ?? 0xFFFFFF,
          text: _unescape(rawText),
        ),
      );
    }
    return items;
  }

  /// JSON 数组：`[{"time":1.2,"text":"..","color":16777215,"mode":1}]`
  static List<DanmakuItem> _parseJson(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! List) return const [];
      final items = <DanmakuItem>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final timeValue = entry['time'] ?? entry['t'] ?? entry['progress'];
        final textValue = entry['text'] ?? entry['content'] ?? entry['m'];
        if (textValue is! String || textValue.isEmpty) continue;
        final time = timeValue is num
            ? timeValue.toDouble()
            : double.tryParse('$timeValue');
        if (time == null) continue;
        items.add(
          DanmakuItem(
            time: time,
            text: textValue,
            color: (entry['color'] is num)
                ? (entry['color'] as num).toInt()
                : 0xFFFFFF,
            mode: (entry['mode'] is num) ? (entry['mode'] as num).toInt() : 1,
          ),
        );
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static String _unescape(String text) {
    return text
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&amp;', '&');
  }
}
