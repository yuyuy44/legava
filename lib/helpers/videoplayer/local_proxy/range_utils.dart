/// HTTP Range 纯函数（本地缓存代理内核）
///
/// 全部为无副作用纯函数，便于单测覆盖边界情况。
library;

/// 半开区间 [start, end) 的字节范围
class ByteRange {
  const ByteRange(this.start, this.end);

  final int start;
  final int end; // 不含

  int get length => end - start;

  @override
  bool operator ==(Object other) =>
      other is ByteRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '[$start,$end)';
}

/// Range 解析结果：range 为 null 表示无 Range 头（请求全部），
/// isUnsatisfiable 为 true 表示应返回 416。
class RangeParseResult {
  const RangeParseResult({this.range, this.isUnsatisfiable = false});

  final ByteRange? range;
  final bool isUnsatisfiable;
}

class RangeUtils {
  RangeUtils._();

  /// 解析 Range 头（对应上游 ExoPlayer 的 Range 请求）
  ///
  /// 支持 `bytes=0-99` / `bytes=100-` / `bytes=-500`，
  /// 多段 `bytes=0-9,20-29` 取第一段（播放器通常只发单段）。
  /// 越界钳制到 total，非法/不满足返回 isUnsatisfiable。
  static RangeParseResult parseRangeHeader(String? header, int total) {
    if (header == null || header.trim().isEmpty) {
      return const RangeParseResult();
    }
    if (total <= 0) {
      return const RangeParseResult(isUnsatisfiable: true);
    }
    final raw = header.trim();
    if (!raw.startsWith('bytes=')) {
      return const RangeParseResult(isUnsatisfiable: true);
    }
    final first = raw.substring(6).split(',').first.trim();
    if (first.isEmpty) {
      return const RangeParseResult(isUnsatisfiable: true);
    }
    final dash = first.indexOf('-');
    if (dash < 0) {
      return const RangeParseResult(isUnsatisfiable: true);
    }

    final left = first.substring(0, dash).trim();
    final right = first.substring(dash + 1).trim();
    late int start;
    late int endExclusive;
    if (left.isEmpty) {
      // 后缀范围 bytes=-500：取最后 500 字节
      final suffix = int.tryParse(right);
      if (suffix == null || suffix <= 0) {
        return const RangeParseResult(isUnsatisfiable: true);
      }
      start = suffix >= total ? 0 : total - suffix;
      endExclusive = total;
    } else {
      final parsedStart = int.tryParse(left);
      if (parsedStart == null || parsedStart < 0 || parsedStart >= total) {
        return const RangeParseResult(isUnsatisfiable: true);
      }
      start = parsedStart;
      if (right.isEmpty) {
        endExclusive = total;
      } else {
        final parsedEnd = int.tryParse(right);
        if (parsedEnd == null || parsedEnd < start) {
          return const RangeParseResult(isUnsatisfiable: true);
        }
        endExclusive = parsedEnd + 1 > total ? total : parsedEnd + 1;
      }
    }
    if (start >= endExclusive) {
      return const RangeParseResult(isUnsatisfiable: true);
    }
    return RangeParseResult(range: ByteRange(start, endExclusive));
  }

  /// 构造 Content-Range 头值：`bytes start-end/total`（end 含）
  static String buildContentRange(ByteRange range, int total) =>
      'bytes ${range.start}-${range.end - 1}/$total';

  /// 合并重叠/相邻区间，返回规范化后的半开区间列表
  static List<ByteRange> mergeCoverage(Iterable<ByteRange> ranges) {
    final sorted = ranges
        .where((r) => r.length > 0)
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (sorted.isEmpty) return const [];

    final merged = <ByteRange>[];
    var cur = sorted.first;
    for (var i = 1; i < sorted.length; i++) {
      final next = sorted[i];
      if (next.start <= cur.end) {
        cur = ByteRange(cur.start, next.end > cur.end ? next.end : cur.end);
      } else {
        merged.add(cur);
        cur = next;
      }
    }
    merged.add(cur);
    return merged;
  }

  /// 请求区间是否已被缓存覆盖
  static bool isFullyCovered(ByteRange request, Iterable<ByteRange> coverage) {
    var cursor = request.start;
    for (final r in mergeCoverage(coverage)) {
      if (r.start > cursor) return false;
      if (r.end > cursor) cursor = r.end;
      if (cursor >= request.end) return true;
    }
    return cursor >= request.end;
  }
}
