/// 自然排序比较器 - 对应原 Android 项目的 AlphanumComparator.kt
/// 
/// 自然排序会将数字部分作为数值比较，而不是字符串比较
/// 例如: ["1", "2", "10"] 会排序为 ["1", "2", "10"] 而不是 ["1", "10", "2"]
class AlphanumComparator {
  /// 比较两个字符串（自然排序）
  ///
  /// 对应原项目 AlphanumComparator.kt Line 10-48。
  /// 原项目是**按分段（chunk）**比较，不是逐字符比较：
  /// 分段 = 最长的连续数字串，或最长的连续非数字串；
  /// 两段都是数字时先比长度（短的较小）、长度相同再逐位比；否则整段按字符串比较。
  /// 逐字符实现会在 "backup1.zip" vs "backup-1" 这类输入上给出相反结果，故此处照抄原实现。
  static int compare(String s1, String s2) {
    var thisMarker = 0;
    var thatMarker = 0;
    final s1Length = s1.length;
    final s2Length = s2.length;

    while (thisMarker < s1Length && thatMarker < s2Length) {
      final thisChunk = _getChunk(s1, s1Length, thisMarker);
      thisMarker += thisChunk.length;

      final thatChunk = _getChunk(s2, s2Length, thatMarker);
      thatMarker += thatChunk.length;

      int result;
      if (_isDigit(thisChunk[0]) && _isDigit(thatChunk[0])) {
        // 都是数字段：先比长度（对应原项目 thisChunkLength - thatChunk.length）
        final thisChunkLength = thisChunk.length;
        result = thisChunkLength - thatChunk.length;
        if (result == 0) {
          // 长度相同，第一位不同的数字决定大小
          for (var i = 0; i < thisChunkLength; i++) {
            result = thisChunk.codeUnitAt(i) - thatChunk.codeUnitAt(i);
            if (result != 0) return result;
          }
        }
      } else {
        result = thisChunk.compareTo(thatChunk);
      }

      if (result != 0) return result;
    }

    return s1Length - s2Length;
  }

  /// 取从 [marker] 开始的一个分段（对应原项目 getChunk Line 50-76）
  static String _getChunk(String string, int length, int marker) {
    var current = marker;
    final chunk = StringBuffer();
    var c = string[current];
    chunk.write(c);
    current++;
    if (_isDigit(c)) {
      while (current < length) {
        c = string[current];
        if (!_isDigit(c)) break;
        chunk.write(c);
        current++;
      }
    } else {
      while (current < length) {
        c = string[current];
        if (_isDigit(c)) break;
        chunk.write(c);
        current++;
      }
    }
    return chunk.toString();
  }

  /// 判断是否为数字字符（对应原项目 isDigit Line 78-80）
  static bool _isDigit(String char) {
    return char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57; // '0' - '9'
  }

  /// 忽略大小写的自然排序比较
  static int compareIgnoreCase(String s1, String s2) {
    return compare(s1.toLowerCase(), s2.toLowerCase());
  }
}

/// List 扩展 - 自然排序
extension AlphanumSortExtension on List<String> {
  /// 自然排序（原地排序）
  void sortAlphanum({bool ignoreCase = false}) {
    sort((a, b) {
      if (ignoreCase) {
        return AlphanumComparator.compareIgnoreCase(a, b);
      } else {
        return AlphanumComparator.compare(a, b);
      }
    });
  }

  /// 自然排序（返回新列表）
  List<String> sortedAlphanum({bool ignoreCase = false}) {
    final newList = List<String>.from(this);
    newList.sortAlphanum(ignoreCase: ignoreCase);
    return newList;
  }
}
