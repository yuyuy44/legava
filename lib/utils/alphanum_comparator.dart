/// 自然排序比较器 - 对应原 Android 项目的 AlphanumComparator.kt
/// 
/// 自然排序会将数字部分作为数值比较，而不是字符串比较
/// 例如: ["1", "2", "10"] 会排序为 ["1", "2", "10"] 而不是 ["1", "10", "2"]
class AlphanumComparator {
  /// 比较两个字符串（自然排序）
  static int compare(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return -1;
    if (s2.isEmpty) return 1;

    int i1 = 0;
    int i2 = 0;

    while (i1 < s1.length && i2 < s2.length) {
      final char1 = s1[i1];
      final char2 = s2[i2];

      // 如果都是数字，进行数值比较
      if (_isDigit(char1) && _isDigit(char2)) {
        final numResult = _compareNumbers(s1, i1, s2, i2);
        if (numResult != 0) return numResult;

        // 跳过已比较的数字
        while (i1 < s1.length && _isDigit(s1[i1])) {
          i1++;
        }
        while (i2 < s2.length && _isDigit(s2[i2])) {
          i2++;
        }
      } else {
        // 字符比较
        if (char1 != char2) {
          return char1.codeUnitAt(0).compareTo(char2.codeUnitAt(0));
        }
        i1++;
        i2++;
      }
    }

    // 如果一个字符串还有剩余字符
    if (i1 < s1.length) return 1;
    if (i2 < s2.length) return -1;

    return 0;
  }

  /// 比较数字部分
  static int _compareNumbers(String s1, int start1, String s2, int start2) {
    int i1 = start1;
    int i2 = start2;

    // 找到数字的结束位置
    while (i1 < s1.length && _isDigit(s1[i1])) {
      i1++;
    }
    while (i2 < s2.length && _isDigit(s2[i2])) {
      i2++;
    }

    final len1 = i1 - start1;
    final len2 = i2 - start2;

    // 长度不同，短的较小（除非有前导零）
    if (len1 != len2) {
      // 检查前导零
      final hasLeadingZero1 = len1 > 1 && s1[start1] == '0';
      final hasLeadingZero2 = len2 > 1 && s2[start2] == '0';

      if (hasLeadingZero1 && hasLeadingZero2) {
        return len1.compareTo(len2);
      } else if (hasLeadingZero1) {
        return 1; // 有前导零的较大
      } else if (hasLeadingZero2) {
        return -1;
      } else {
        return len1.compareTo(len2);
      }
    }

    // 长度相同，逐位比较
    for (int i = 0; i < len1; i++) {
      final diff = s1[start1 + i].codeUnitAt(0).compareTo(s2[start2 + i].codeUnitAt(0));
      if (diff != 0) return diff;
    }

    return 0;
  }

  /// 判断是否为数字字符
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
