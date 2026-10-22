/// 应用正则表达式模式 - 对应原 Android 项目的 AppPattern.kt
class AppPattern {
  // JS 代码匹配模式
  static final RegExp jsPattern = RegExp(
    r'<js>([\w\W]*?)</js>|@js:([\w\W]*)',
    caseSensitive: false,
  );

  // 表达式匹配模式 {{...}}
  static final RegExp expPattern = RegExp(r'\{\{([\w\W]*?)\}\}');

  // 图片标签匹配（对应原项目 imgPattern L12）
  // 匹配格式化后的图片格式，支持复杂src属性
  static final RegExp imgPattern = RegExp(
    r"""<img[^>]*src=['"]([^'"]*(?:['"][^>]+\})?)['"][^>]*>""",
  );

  // DataURL 图片类型
  static final RegExp dataUriRegex = RegExp(r'^data:.*?;base64,(.*)');

  /// 标题末尾的段评图 / 视频封面（对应原项目 AppPattern.imgRegex）
  ///
  /// 形如 `第1章 https://xx/cover.jpg`：前段是标题，末段是图片地址。
  static final RegExp imgRegex = RegExp(
    r'(.*)((?:data|https?):[\s\S]+)$',
    caseSensitive: false,
  );

  /// 正文中需要原样保留的富文本段（对应原项目 AppPattern.useHtmlRegex）
  static final RegExp useHtmlRegex = RegExp(
    r'<usehtml>.*?</usehtml>',
    caseSensitive: false,
    dotAll: true,
  );

  /// 目录里的章节字数（对应原项目 AppPattern.wordCountRegex）
  static final RegExp wordCountRegex = RegExp(
    r'(?:^|字数[：:、]?|\s+)([0-9万千百\.]{1,6}字)',
  );

  // 书名中的作者信息匹配
  static final RegExp nameRegex = RegExp(r'\s+作\s*者.*|\s+\S+\s+著');

  // 作者信息匹配
  static final RegExp authorRegex = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');

  // 文件名非法字符匹配
  static final RegExp fileNameRegex = RegExp(r'[\\/:*?"<>|.]');
  static final RegExp fileNameRegex2 = RegExp(r'[\\/:*?"<>|]');

  // 分组分隔符匹配（逗号、分号、中文逗号、中文分号）
  static final RegExp splitGroupRegex = RegExp(r'[,;，；]');

  // 章节序号匹配
  static final RegExp titleNumPattern = RegExp(r'(第)(.+?)(章)');

  // 书源调试信息符号
  static final RegExp debugMessageSymbolRegex = RegExp(r'[⇒◇┌└≡]');

  // 所有标点符号
  //
  // 原项目是 Java/Kotlin 的 `\p{P}`（Unicode 标点类别）。Dart 的 RegExp 默认
  // **不支持** `\p{...}`，且不会报错——`\p{P}` 会被当成字面量 `p{P}`，
  // 于是这个正则永远匹配不到标点符号（静默给错结果）。
  // 必须显式传 `unicode: true` 才能启用 Unicode 属性转义。
  static final RegExp bdRegex = RegExp(r'(\p{P})+', unicode: true);

  // 换行符
  static final RegExp rnRegex = RegExp(r'[\r\n]');

  // 不发音段落判断
  //
  // 同样是 `\p{...}` 属性转义，必须 `unicode: true`。
  // 少了这个开关时，朗读服务的两处逻辑都会失效：
  // ① `replaceAll(notReadAloudRegex, '')` 删不掉纯标点段落；
  // ② `contains(notReadAloudRegex)` 恒为 false，跳过纯标点段落的循环不生效。
  static final RegExp notReadAloudRegex = RegExp(
    r'^(\s|\p{C}|\p{P}|\p{Z}|\p{S})+$',
    unicode: true,
  );

  // XML Content-Type 匹配
  static final RegExp xmlContentTypeRegex = RegExp(
    r'(application|text)/\w*\+?xml.*',
  );

  // 分号
  static final RegExp semicolonRegex = RegExp(r';');

  // 等号
  static final RegExp equalsRegex = RegExp(r'=');

  // 空白字符
  static final RegExp spaceRegex = RegExp(r'\s+');

  // 正则特殊字符
  static final RegExp regexCharRegex = RegExp(r'[{}()\[\].+*?^$\\|]');

  // 换行符（LF）
  static final RegExp lfRegex = RegExp(r'\n');

  // 书籍文件扩展名匹配（对应原项目 bookFileRegex）
  static final RegExp bookFileRegex = RegExp(
    r'.*\.(txt|epub|umd|pdf|mobi|azw3|azw)$',
    caseSensitive: false,
  );

  // 压缩文件扩展名匹配（对应原项目 archiveFileRegex）
  static final RegExp archiveFileRegex = RegExp(
    r'.*\.(zip|rar|7z)$',
    caseSensitive: false,
  );

  // 书籍分类分隔符匹配（对应原项目 BaseBook.getKindList 的 splitNotBlank(",", "\n")）
  // 用于 getKindList() 分割 kind 字段，在 build 调用链中频繁使用，提取为 static final 避免重复编译
  static final RegExp kindSplitRegex = RegExp(r'[,\n]');

  // 发现规则分隔符匹配（对应原项目 "(&&|\n)+".toRegex()）
  // 用于 book_source_extensions 和 rss_source_extensions 解析发现/分类规则
  static final RegExp exploreKindSplitRegex = RegExp(r'(&&|\n)+');
}
