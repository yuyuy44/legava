/// UMD 头部信息（对应原项目 UmdHeader）
library;

/// Dart 中的 ByteType 类型别名（8位有符号整数）
typedef ByteType = int;

/// UMD 头部信息（对应原项目 me.ag2s.umdlib.domain.UmdHeader）
class UmdHeader {
  ByteType umdType = 0;
  String? title;
  String? author;
  String? year;
  String? month;
  String? day;
  String? bookType;
  String? bookMan;
  String? shopKeeper;

  @override
  String toString() {
    return 'UmdHeader{'
        'umdType=$umdType, '
        "title='$title', "
        "author='$author', "
        "year='$year', "
        "month='$month', "
        "day='$day', "
        "bookType='$bookType', "
        "bookMan='$bookMan', "
        "shopKeeper='$shopKeeper'}";
  }
}
