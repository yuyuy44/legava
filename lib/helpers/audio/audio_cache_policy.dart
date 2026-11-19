import 'dart:convert';

import '../../utils/md5_utils.dart';
import 'audio_cache_key.dart';

/// 音频缓存策略（对应上游 AudioCachePolicy）
class AudioCachePolicy {
  AudioCachePolicy._();

  /// 允许的扩展名白名单（对应上游 CACHEABLE_EXTENSIONS）
  static const Set<String> cacheableExtensions = {
    'mp3', 'm4a', 'aac', 'ogg', 'opus', 'wav', 'flac',
    'webm', 'amr', '3gp', 'mp4', 'wma', 'aiff', 'alac', 'mkv',
  };

  /// 文件名正则（对应上游 FILE_NAME_PATTERN）
  static final RegExp fileNamePattern = RegExp(
    r'^(\d{5,})_([0-9a-f]{16})_.+_([0-9a-f]{16})_([0-9a-f]{8})\.([a-z0-9]{2,6})$',
  );

  /// 范围归一化（对应上游 normalizeRange）
  ///
  /// UI 传 1-based，调用前已减 1；这里按 0-based 半开区间钳制。
  static List<int>? normalizeRange(int start, int endInclusive, int count) {
    if (start < 0 || endInclusive < start || start >= count) return null;
    final end = endInclusive > count - 1 ? count - 1 : endInclusive;
    return [for (var i = start; i <= end; i++) i];
  }

  /// 播放 URL 是否可缓存（对应上游 requireCacheablePlayUrl）
  ///
  /// 空串、JSON 数组（多段音频）、HLS（.m3u8/.m3u）一律拒绝。
  static bool isCacheablePlayUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) return false;
    final path = trimmed.split('?').first.toLowerCase();
    if (path.endsWith('.m3u8') || path.endsWith('.m3u')) return false;
    return true;
  }

  /// 扩展名检测（对应上游 detectExtension）
  ///
  /// Content-Type 优先，其次 finalUrl、playUrl；不可缓存返回 null。
  static String? detectExtension({
    String? contentType,
    String? finalUrl,
    required String playUrl,
  }) {
    final ct = contentType?.split(';').first.trim().toLowerCase() ?? '';
    if (ct.contains('mpegurl')) return null;
    final byType = _extensionByContentType(ct);
    if (byType != null) return byType;
    for (final candidate in [finalUrl, playUrl]) {
      if (candidate == null || candidate.isEmpty) continue;
      final path = candidate.split('?').first.toLowerCase();
      final dot = path.lastIndexOf('.');
      if (dot < 0) continue;
      final ext = path.substring(dot + 1);
      if (ext == 'm3u8' || ext == 'm3u') return null;
      if (cacheableExtensions.contains(ext)) return ext;
    }
    return null;
  }

  static String? _extensionByContentType(String ct) {
    if (ct.contains('mpeg') || ct.contains('mp3')) return 'mp3';
    if (ct.contains('m4a') || ct.contains('mp4')) return 'm4a';
    const mapping = {
      'audio/aac': 'aac',
      'audio/ogg': 'ogg',
      'audio/opus': 'opus',
      'audio/wav': 'wav',
      'audio/x-wav': 'wav',
      'audio/flac': 'flac',
      'audio/webm': 'webm',
      'audio/amr': 'amr',
      'audio/3gpp': '3gp',
      'audio/x-ms-wma': 'wma',
    };
    for (final entry in mapping.entries) {
      if (ct.contains(entry.key)) return entry.value;
    }
    return null;
  }

  /// 标题安全化（对应上游 safeTitle）
  static String safeTitle(String title) {
    var result = title
        // 去 ISO 控制字符
        .split('')
        .where((c) => c.codeUnitAt(0) >= 0x20)
        .join()
        .trim();
    // 上游 normalizeFileName 替换非法文件名字符
    result = result.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    // 去首尾下划线
    result = result.replaceAll(RegExp(r'^_+|_+$'), '');
    if (result.isEmpty) result = 'chapter';
    if (result.length > 40) result = result.substring(0, 40);
    result = result.replaceAll(RegExp(r'[. ]+$'), '');
    return result.isEmpty ? 'chapter' : result;
  }

  /// 构造缓存文件名（对应上游 Policy 88-97）
  static String fileName({
    required int chapterIndex,
    required AudioCacheKey key,
    required String chapterTitle,
    required String playUrl,
    required String revision,
    required String extension,
  }) {
    final index = chapterIndex.toString().padLeft(5, '0');
    return '${index}_${key.value}_${safeTitle(chapterTitle)}_'
        '${MD5Utils.md5Encode16(playUrl)}_$revision.$extension';
  }

  /// 解析文件名（对应上游 parseFileName；标题不参与身份）
  static ParsedCacheFileName? parseFileName(String name) {
    final match = fileNamePattern.firstMatch(name);
    if (match == null) return null;
    final key = AudioCacheKey.parse(match.group(2)!);
    if (key == null) return null;
    return ParsedCacheFileName(
      chapterIndex: int.tryParse(match.group(1)!) ?? 0,
      key: key,
      extension: match.group(5)!,
    );
  }

  /// 完整性判断（对应上游 isCompleteFile）
  static bool isCompleteFile(int actual, int? expected) =>
      actual > 0 && (expected == null || actual == expected);

  /// 完成标记内容（对应上游 AudioCacheMetadata.encode）
  static String encodeMetadata(String playUrl) =>
      '1\n${MD5Utils.md5Encode16(playUrl)}\n$playUrl';

  /// 完成标记校验（对应上游 decode），失败返回 null
  static String? decodeMetadata(String text, {required String expectedPlayUrl}) {
    final parts = text.split('\n');
    if (parts.length < 3 || parts[0] != '1') return null;
    if (parts[1] != MD5Utils.md5Encode16(expectedPlayUrl)) return null;
    // playUrl 本身可能含换行（极罕见），取剩余全部拼回
    final playUrl = parts.sublist(2).join('\n');
    return playUrl == expectedPlayUrl ? playUrl : null;
  }

  /// base64 编码的元数据（文件读取统一用 UTF-8）
  static String encodeMetadataBase64(String playUrl) =>
      base64Encode(utf8.encode(encodeMetadata(playUrl)));
}

class ParsedCacheFileName {
  const ParsedCacheFileName({
    required this.chapterIndex,
    required this.key,
    required this.extension,
  });

  final int chapterIndex;
  final AudioCacheKey key;
  final String extension;
}
