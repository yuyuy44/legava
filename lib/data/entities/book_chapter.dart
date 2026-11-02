import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/constants/app_log.dart';
import '../../exceptions/regex_timeout_exception.dart';
import '../../utils/network_utils.dart';
import '../../utils/json_utils.dart';
import 'replace_rule.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../models/analyze_rule/rule_data_interface.dart';
import '../../helpers/rule_big_data_help.dart';
import '../../constants/app_pattern.dart';
import '../../utils/chinese_utils.dart';
import '../../utils/regex_extensions.dart';
import '../../helpers/config/app_config.dart';
import '../../utils/md5_utils.dart';

import 'dart:async';
part 'book_chapter.g.dart';

/// 书籍章节实体类 - 对应原 Android 项目的 BookChapter.kt
@JsonSerializable()
class BookChapter with RuleDataInterface {
  // 章节URL
  @JsonKey(name: 'url', defaultValue: '')
  String url;

  // 书籍URL
  @JsonKey(name: 'book_url', defaultValue: '')
  String bookUrl;

  // 章节标题
  @JsonKey(name: 'title', defaultValue: '')
  String title;

  // 是否为卷名
  @JsonKey(name: 'is_volume', defaultValue: false)
  bool isVolume;

  // 基础URL（用来拼接相对URL，对应原项目 baseUrl）
  @JsonKey(name: 'base_url', defaultValue: '')
  String baseUrl;

  // 章节序号（对应原项目 index）
  @JsonKey(name: 'index', defaultValue: 0)
  int index;

  // 是否VIP（对应原项目 isVip）
  @JsonKey(name: 'is_vip', defaultValue: false)
  bool isVip;

  // 是否已购买（对应原项目 isPay）
  @JsonKey(name: 'is_pay', defaultValue: false)
  bool isPay;

  // 资源URL
  /// 章节配图（对应上游 imgUrl：标题段评图 / 视频封面）
  @JsonKey(name: 'img_url')
  String? imgUrl;

  @JsonKey(name: 'resource_url')
  String? resourceUrl;

  // 标签
  @JsonKey(name: 'tag')
  String? tag;

  // 本章节字数（对应原项目 wordCount）
  @JsonKey(name: 'word_count')
  String? wordCount;

  // 章节起始位置（对应原项目 start，Long? 映射为 int?）
  @JsonKey(name: 'start')
  int? start;

  // 章节终止位置（对应原项目 end，Long? 映射为 int?）
  @JsonKey(name: 'end')
  int? end;

  // 自定义变量
  @JsonKey(name: 'variable')
  String? variable;

  // EPUB书籍当前章节的fragmentId（对应原项目 startFragmentId）
  @JsonKey(name: 'start_fragment_id')
  String? startFragmentId;

  // EPUB书籍下一章节的fragmentId（对应原项目 endFragmentId）
  @JsonKey(name: 'end_fragment_id')
  String? endFragmentId;

  // 标题MD5（对应原项目 titleMD5，用于生成文件名）
  @JsonKey(name: 'title_md5')
  String? titleMD5;

  // variableMap 缓存（对应原项目 by lazy 懒加载，首次访问后缓存）
  Map<String, String>? _variableMapCache;

  BookChapter({
    this.url = '',
    this.bookUrl = '',
    this.title = '',
    this.isVolume = false,
    this.baseUrl = '',
    this.index = 0,
    this.isVip = false,
    this.isPay = false,
    this.imgUrl,
    this.resourceUrl,
    this.tag,
    this.wordCount,
    this.start,
    this.end,
    this.variable,
    this.startFragmentId,
    this.endFragmentId,
    this.titleMD5,
  });

  factory BookChapter.fromJson(Map<String, dynamic> json) =>
      _$BookChapterFromJson(JsonUtils.camelToSnakeKeys(json));
  Map<String, dynamic> toJson() => _$BookChapterToJson(this);

  /// 获取显示标题（对应原项目 BookChapter.getDisplayTitle）
  ///
  /// 注意：虽然数据库更新是异步的，但为了对齐原项目的同步语义，
  /// 此方法保持同步，数据库更新在后台异步执行
  String getDisplayTitle({
    List<ReplaceRule>? replaceRules,
    bool useReplace = true,
    bool chineseConvert = true,
  }) {
    // 1. 移除换行符（对应原项目 title.replace(AppPattern.rnRegex, "")）
    var displayTitle = title.replaceAll(AppPattern.rnRegex, '');

    // 2. 简繁转换（对应原项目 ChineseUtils.t2s/s2t）
    if (chineseConvert) {
      // 从配置读取 chineseConverterType（对应原项目 AppConfig.chineseConverterType）
      // 0 = 不转换, 1 = 繁体转简体, 2 = 简体转繁体
      //
      // AppConfig 未初始化时（后台 isolate / 单测）按「不转换」处理：
      // 章节标题渲染不能因为读配置失败而中断整条目录解析。
      int chineseConverterType;
      try {
        chineseConverterType = AppConfig.instance.chineseConverterType;
      } catch (_) {
        chineseConverterType = 0;
      }
      switch (chineseConverterType) {
        case 1:
          displayTitle = ChineseUtils.t2s(displayTitle);
          break;
        case 2:
          displayTitle = ChineseUtils.s2t(displayTitle);
          break;
      }
    }

    // 3. 应用替换规则（对应原项目 replaceRules.forEach）
    if (useReplace && replaceRules != null) {
      for (final rule in replaceRules) {
        if (rule.pattern.isEmpty || !rule.isEnabled) {
          continue;
        }

        try {
          String replaced;
          if (rule.isRegex) {
            // 正则替换：走 RegexExtensions.replaceSync，对应原项目
            // displayTitle.replace(item.regex, item.replacement, timeout)：
            // - `$1` 等分组回引按 Java appendReplacement 语义展开
            //   （Dart 的 replaceAll 不展开，会把 `第$1章` 原样插进去）
            // - replacement 以 `@js:` 开头时跑 JS，`result` 是当前匹配文本
            replaced = RegexExtensions.replaceSync(
              displayTitle,
              rule.regex,
              rule.replacement,
            );
          } else {
            // 普通文本替换
            replaced = displayTitle.replaceAll(rule.pattern, rule.replacement);
          }

          // 只有替换结果"非空且非纯空白"时才更新。
          //
          // 原项目用 Kotlin 的 isNotBlank()：包含至少一个非空白字符才为真。
          // 若用 isNotEmpty，替换结果为纯空格时会被应用，与原项目不一致
          //（此时原项目保留替换前的值）。
          if (replaced.trim().isNotEmpty) {
            displayTitle = replaced;
          }
        } on RegexTimeoutException catch (_) {
          // 对应原项目 catch (e: RegexTimeoutException)：只有超时才禁用规则并写库。
          //（标题替换这条路径是同步的、没有超时机制，这个分支只为保持对齐保留。）
          rule.isEnabled = false;
          // 异步更新数据库，不阻塞当前流程（对齐原项目的同步语义）
          unawaited(appDb.replaceRuleDao
              .updateReplaceRule(replaceRule: rule)
              .catchError((dbError) {
            AppLog().put('禁用替换规则 ${rule.name} 失败', error: dbError);
          }));
        } catch (e) {
          // 对应原项目 catch (e: Exception)：**只记日志 + toast，不禁用规则**
          //
          // 改前这里写的是 `if (e is FormatException)` —— 把「正则语法错误 /
          // 回引错误」也当成超时去 `isEnabled = false` 并写进数据库。
          // 原项目只在 RegexTimeoutException 时禁用规则，语法错误（item.regex
          // 是 lazy，非法 pattern 会在取用时抛）只是记日志跳过。
          // 后果：一条写错的替换规则会被 legava **永久禁用**。
          AppLog().put(
            '${rule.name}替换出错\n替换内容\n$displayTitle',
            error: e,
            toast: true,
          );
        }
      }
    }

    return displayTitle;
  }

  /// 获取绝对URL（对应原项目 getAbsoluteURL）
  String getAbsoluteURL() {
    // 二级目录解析的卷链接为空，返回目录页的链接
    if (url.startsWith(title) && isVolume) {
      return baseUrl;
    }

    // 分离 URL 和参数部分（复用 AnalyzeUrl.paramPattern）
    final match = AnalyzeUrl.paramPattern.firstMatch(url);

    String urlBefore;
    if (match != null) {
      urlBefore = url.substring(0, match.start);
    } else {
      urlBefore = url;
    }

    // 转换 URL 部分为绝对路径
    final urlAbsoluteBefore = NetworkUtils.getAbsoluteURL(baseUrl, urlBefore);

    // 如果有参数部分，拼接回去
    if (match != null) {
      return '$urlAbsoluteBefore${url.substring(match.start)}';
    }

    return urlAbsoluteBefore;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BookChapter && other.url == url;
  }

  @override
  int get hashCode => url.hashCode;

  BookChapter copyWith({
    String? url,
    String? bookUrl,
    String? title,
    bool? isVolume,
    String? baseUrl,
    int? index,
    bool? isVip,
    bool? isPay,
    String? resourceUrl,
    String? tag,
    String? wordCount,
    int? start,
    int? end,
    String? variable,
    String? startFragmentId,
    String? endFragmentId,
    String? titleMD5,
  }) {
    return BookChapter(
      url: url ?? this.url,
      bookUrl: bookUrl ?? this.bookUrl,
      title: title ?? this.title,
      isVolume: isVolume ?? this.isVolume,
      baseUrl: baseUrl ?? this.baseUrl,
      index: index ?? this.index,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      resourceUrl: resourceUrl ?? this.resourceUrl,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      start: start ?? this.start,
      end: end ?? this.end,
      variable: variable ?? this.variable,
      startFragmentId: startFragmentId ?? this.startFragmentId,
      endFragmentId: endFragmentId ?? this.endFragmentId,
      titleMD5: titleMD5 ?? this.titleMD5,
    );
  }

  /// 获取变量映射表（对应原项目 variableMap，by lazy 懒加载）
  @override
  Map<String, String> get variableMap {
    // 使用缓存（对应原项目 by lazy，首次访问后缓存）
    if (_variableMapCache != null) {
      return _variableMapCache!;
    }

    if (variable == null || variable!.isEmpty) {
      _variableMapCache = {};
      return _variableMapCache!;
    }

    try {
      final decoded = jsonDecode(variable!) as Map<String, dynamic>;
      _variableMapCache =
          decoded.map((key, value) => MapEntry(key, value.toString()));
      return _variableMapCache!;
    } catch (e) {
      _variableMapCache = {};
      return _variableMapCache!;
    }
  }

  /// 保存变量（对应原项目 putVariable）
  @override
  bool putVariable(String key, String? value) {
    final keyExist = variable != null && variable!.contains(key);

    // 解析现有的 variable JSON
    Map<String, dynamic> vars = {};
    if (variable != null && variable!.isNotEmpty) {
      try {
        vars = Map<String, dynamic>.from(jsonDecode(variable!) as Map);
      } catch (e) {
        // 如果解析失败，使用空 Map
      }
    }

    if (value == null || value.isEmpty) {
      // 删除变量
      vars.remove(key);
    } else {
      // 设置新值
      vars[key] = value;
    }

    // 转换回 JSON 字符串
    variable = jsonEncode(vars);

    // 清除 variableMap 缓存（variable 已变化，对应原项目 by lazy 缓存失效）
    _variableMapCache = null;

    return keyExist;
  }

  /// 获取变量（小变量从 variable 字段读取）
  @override
  String getVariable(String key) {
    // 先从内存中的 variable 字段读取
    if (variable != null && variable!.isNotEmpty) {
      try {
        final vars = Map<String, dynamic>.from(jsonDecode(variable!) as Map);
        final value = vars[key]?.toString();
        if (value != null && value.isNotEmpty) {
          return value;
        }
      } catch (e) {
        // 解析失败，继续尝试大变量
      }
    }

    // 如果小变量不存在，尝试从文件系统读取大变量
    final bigValue = getBigVariable(key);
    if (bigValue != null && bigValue.isNotEmpty) {
      return bigValue;
    }

    return '';
  }

  // ==================== RuleDataInterface 实现 ====================

  String getRule() {
    // 返回章节URL作为规则标识
    return url;
  }

  dynamic getSource() {
    // 章节没有额外的源数据，返回 null
    return null;
  }

  /// 保存大变量（对应原项目 putBigVariable）
  @override
  void putBigVariable(String key, String? value) {
    RuleBigDataHelp.putChapterVariable(bookUrl, url, key, value);
  }

  /// 获取大变量（对应原项目 getBigVariable）
  @override
  String? getBigVariable(String key) {
    return RuleBigDataHelp.getChapterVariable(bookUrl, url, key);
  }

  // ==================== 辅助方法（对应原项目 BookChapter.kt）====================

  /// 生成主键字符串（对应原项目 primaryStr）
  String primaryStr() {
    return bookUrl + url;
  }

  /// 确保 titleMD5 已初始化（对应原项目 ensureTitleMD5Init）
  void ensureTitleMD5Init() {
    if (titleMD5 == null || titleMD5!.isEmpty) {
      titleMD5 = MD5Utils.md5Encode16(title);
    }
  }

  /// 获取章节文件名（对应原项目 getFileName）
  ///
  /// [suffix] 文件后缀，默认为 "nb"
  /// 返回格式：00001-{md5}.nb
  String getFileName({String suffix = 'nb'}) {
    ensureTitleMD5Init();
    // Dart 中没有 String.format，使用字符串插值
    return '${index.toString().padLeft(5, '0')}-$titleMD5.$suffix';
  }

  /// 获取字体文件名（对应原项目 getFontName）
  ///
  /// 返回格式：00001-{md5}.ttf
  String getFontName() {
    ensureTitleMD5Init();
    return '${index.toString().padLeft(5, '0')}-$titleMD5.ttf';
  }
}
