/// 中文工具类 - 对应原 Android 项目的 ChineseUtils.kt
library;

import 'package:flutter_open_chinese_convert/flutter_open_chinese_convert.dart';

/// 转换类型枚举（对应原项目的 TransType）
enum TransType {
  /// 繁体转简体
  traditionalToSimple,

  /// 简体转繁体
  simpleToTraditional,
}

class ChineseUtils {
  /// 是否已修复 T2S 字典（对应原项目的 fixed 变量）
  static bool _fixed = false;

  /// 排除列表（对应原项目 Line 31-47）
  static const List<String> _excludeList = [
    "槃",
    "划槳",
    "列根",
    "雪梨",
    "雪糕",
    "多士",
    "起司",
    "芝士",
    "沙芬",
    "母音",
    "华乐",
    "民乐",
    "晶元",
    "晶片",
    "映像",
    "明覆",
    "明瞭",
    "新力",
    "新喻",
    "零錢",
    "零钱",
    "離線",
    "碟片",
    "模組",
    "桌球",
    "案頭",
    "機車",
    "電漿",
    "鳳梨",
    "魔戒",
    "載入",
    "菲林",
    "整合",
    "變數",
    "解碼",
    "散钱",
    "插水",
    "房屋",
    "房价",
    "快取",
    "德士",
    "建立",
    "常式",
    "席丹",
    "布殊",
    "布希",
    "巴哈",
    "巨集",
    "夜学",
    "向量",
    "半形",
    "加彭",
    "列印",
    "函式",
    "全形",
    "光碟",
    "介面",
    "乳酪",
    "沈船",
    "永珍",
    "演化",
    "牛油",
    "相容",
    "磁碟",
    "菲林",
    "規則",
    "酵素",
    "雷根",
    "饭盒",
    "路易斯",
    "非同步",
    "出租车",
    "周杰倫",
    "马铃薯",
    "馬鈴薯",
    "機械人",
    "電單車",
    "電扶梯",
    "音效卡",
    "飆車族",
    "點陣圖",
    "個入球",
    "顆進球",
    "沃尓沃",
    "晶片集",
    "斯瓦巴",
    "斜角巷",
    "战列舰",
    "快速面",
    "希特拉",
    "太空梭",
    "吐瓦魯",
    "吉布堤",
    "吉布地",
    "史太林",
    "南冰洋",
    "区域网",
    "波札那",
    "解析度",
    "酷洛米",
    "金夏沙",
    "魔獸紀元",
    "高空彈跳",
    "铁达尼号",
    "太空战士",
    "埃及妖后",
    "吉里巴斯",
    "附加元件",
    "魔鬼終結者",
    "純文字檔案",
    "奇幻魔法Melody",
    "列支敦斯登",
  ];

  /// 中文数字映射表
  static const Map<String, int> chineseNumMap = {
    '零': 0,
    '一': 1,
    '二': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
    '百': 100,
    '千': 1000,
    '万': 10000,
    '亿': 100000000,
  };

  /// 阿拉伯数字映射表
  static const Map<int, String> arabicNumMap = {
    0: '零',
    1: '一',
    2: '二',
    3: '三',
    4: '四',
    5: '五',
    6: '六',
    7: '七',
    8: '八',
    9: '九',
    10: '十',
    100: '百',
    1000: '千',
    10000: '万',
    100000000: '亿',
  };

  /// 中文数字转阿拉伯数字
  static int? chineseNumToInt(String chineseNum) {
    if (chineseNum.isEmpty) return null;

    try {
      // 处理简单情况
      if (chineseNumMap.containsKey(chineseNum)) {
        return chineseNumMap[chineseNum];
      }

      int result = 0;
      int temp = 0;
      int unit = 1;

      for (int i = chineseNum.length - 1; i >= 0; i--) {
        final char = chineseNum[i];
        final value = chineseNumMap[char];

        if (value == null) return null;

        if (value < 10) {
          temp = value;
        } else if (value == 10) {
          if (temp == 0) temp = 1;
          result += temp * value;
          temp = 0;
        } else {
          unit = value;
          if (temp > 0) {
            result += temp * unit;
            temp = 0;
          } else {
            result += unit;
          }
          unit = 1;
        }
      }

      result += temp * unit;
      return result;
    } catch (e) {
      return null;
    }
  }

  /// 阿拉伯数字转中文数字（支持 0-9999，对应原项目 NumberFormat）
  static String intToChineseNum(int num) {
    if (num == 0) return '零';
    if (num < 0) return '负${intToChineseNum(-num)}';
    if (num > 99999999) return num.toString();

    final units = ['', '十', '百', '千'];
    final bigUnits = ['', '万', '亿'];

    String result = '';
    int unitIndex = 0;
    bool needZero = false;

    while (num > 0) {
      int section = num % 10000;

      if (section > 0) {
        String sectionStr = _convertSection(section, units);
        if (needZero && !sectionStr.startsWith('零')) {
          result = '零$result';
        }
        result = sectionStr + bigUnits[unitIndex] + result;
        needZero = false;
      } else if (result.isNotEmpty) {
        needZero = true;
      }

      num ~/= 10000;
      unitIndex++;
    }

    return result.isEmpty ? '零' : result;
  }

  /// 转换四位以内的数字
  static String _convertSection(int num, List<String> units) {
    if (num == 0) return '';

    String result = '';
    int unitIndex = 0;
    bool needZero = false;

    while (num > 0) {
      int digit = num % 10;

      if (digit > 0) {
        if (needZero) {
          result = '零$result';
          needZero = false;
        }
        result = arabicNumMap[digit]! + units[unitIndex] + result;
      } else if (result.isNotEmpty) {
        needZero = true;
      }

      num ~/= 10;
      unitIndex++;
    }

    return result;
  }

  /// 判断是否为中文字符
  static bool isChineseChar(String char) {
    if (char.isEmpty) return false;
    final codeUnit = char.codeUnitAt(0);
    return (codeUnit >= 0x4E00 && codeUnit <= 0x9FFF) ||
        (codeUnit >= 0x3400 && codeUnit <= 0x4DBF) ||
        (codeUnit >= 0x20000 && codeUnit <= 0x2A6DF);
  }

  /// 判断字符串是否包含中文
  static bool containsChinese(String text) {
    for (int i = 0; i < text.length; i++) {
      if (isChineseChar(text[i])) {
        return true;
      }
    }
    return false;
  }

  /// 提取字符串中的中文
  static String extractChinese(String text) {
    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (isChineseChar(text[i])) {
        buffer.write(text[i]);
      }
    }
    return buffer.toString();
  }

  /// 移除字符串中的中文
  static String removeChinese(String text) {
    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (!isChineseChar(text[i])) {
        buffer.write(text[i]);
      }
    }
    return buffer.toString();
  }

  /// 繁体转简体（同步版本，基于常用字对照表）
  ///
  /// **Dart 语言限制**：原项目使用同步 Java 库 quick-transfer，
  /// Flutter 的 flutter_open_chinese_convert 仅支持异步 API。
  /// 在同步上下文（如 BookChapter.getDisplayTitle）中无法 await，
  /// 因此提供基于常用字对照表的同步回退实现。
  ///
  /// 对于完整转换，请在异步上下文中使用 [t2sConvert]
  ///
  /// 对应原项目: fun t2s(content: String): String
  /// 如果未修复字典，先调用 fixT2sDict 加载排除列表
  static String t2s(String traditional) {
    if (traditional.isEmpty) return traditional;
    if (!_fixed) {
      fixT2sDict();
    }
    return _applyExcludeListSync(traditional);
  }

  /// 简体转繁体（同步版本，基于常用字对照表）
  ///
  /// **Dart 语言限制**：原项目使用同步 Java 库 quick-transfer，
  /// Flutter 的 flutter_open_chinese_convert 仅支持异步 API。
  /// 在同步上下文中无法 await，因此提供基于常用字对照表的同步回退实现。
  ///
  /// 对于完整转换，请在异步上下文中使用 [s2tConvert]
  static String s2t(String simplified) {
    if (simplified.isEmpty) return simplified;
    return _convertChinese(simplified, _simplifiedToTraditional);
  }

  /// 内部方法：执行中文字符转换
  static String _convertChinese(String input, Map<String, String> map) {
    final buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final char = input[i];
      buffer.write(map[char] ?? char);
    }
    return buffer.toString();
  }

  /// 繁体到简体映射表（常用字）
  static const Map<String, String> _traditionalToSimplified = {
    '個': '个',
    '麼': '么',
    '為': '为',
    '們': '们',
    '從': '从',
    '這': '这',
    '樣': '样',
    '時': '时',
    '動': '动',
    '國': '国',
    '產': '产',
    '後': '后',
    '來': '来',
    '發': '发',
    '現': '现',
    '體': '体',
    '進': '进',
    '會': '会',
    '機': '机',
    '關': '关',
    '門': '门',
    '長': '长',
    '開': '开',
    '東': '东',
    '實': '实',
    '電': '电',
    '頭': '头',
    '業': '业',
    '處': '处',
    '雲': '云',
    '專': '专',
    '車': '车',
    '優': '优',
    '蟲': '虫',
    '見': '见',
    '覺': '觉',
    '對': '对',
    '兩': '两',
    '邊': '边',
    '鬥': '斗',
    '氣': '气',
    '馬': '马',
    '戰': '战',
    '幾': '几',
    '無': '无',
    '說': '说',
    '與': '与',
    '還': '还',
    '點': '点',
    '當': '当',
    '於': '于',
    '學': '学',
    '應': '应',
    '認': '认',
    '識': '识',
    '讓': '让',
    '難': '难',
    '聽': '听',
    '灣': '湾',
    '醫': '医',
    '龍': '龙',
    '導': '导',
    '參': '参',
    '觀': '观',
    '權': '权',
    '響': '响',
    '驚': '惊',
    '護': '护',
    '顯': '显',
    '靈': '灵',
    '愛': '爱',
    '筆': '笔',
    '畫': '画',
    '節': '节',
    '葉': '叶',
    '號': '号',
    '語': '语',
    '貝': '贝',
    '風': '风',
    '飛': '飞',
    '飯': '饭',
    '館': '馆',
    '鬆': '松',
    '鹹': '咸',
    '麵': '面',
  };

  /// 简体到繁体映射表（常用字）
  static const Map<String, String> _simplifiedToTraditional = {
    '个': '個',
    '么': '麼',
    '为': '為',
    '们': '們',
    '从': '從',
    '这': '這',
    '样': '樣',
    '时': '時',
    '动': '動',
    '国': '國',
    '产': '產',
    '后': '後',
    '来': '來',
    '发': '發',
    '现': '現',
    '体': '體',
    '进': '進',
    '会': '會',
    '机': '機',
    '关': '關',
    '门': '門',
    '长': '長',
    '开': '開',
    '东': '東',
    '实': '實',
    '电': '電',
    '头': '頭',
    '业': '業',
    '处': '處',
    '云': '雲',
    '专': '專',
    '车': '車',
    '优': '優',
    '虫': '蟲',
    '见': '見',
    '觉': '覺',
    '对': '對',
    '两': '兩',
    '边': '邊',
    '斗': '鬥',
    '气': '氣',
    '马': '馬',
    '战': '戰',
    '几': '幾',
    '无': '無',
    '说': '說',
    '与': '與',
    '还': '還',
    '点': '點',
    '当': '當',
    '于': '於',
    '学': '學',
    '应': '應',
    '认': '認',
    '识': '識',
    '让': '讓',
    '难': '難',
    '听': '聽',
    '湾': '灣',
    '医': '醫',
    '龙': '龍',
    '导': '導',
    '参': '參',
    '观': '觀',
    '权': '權',
    '响': '響',
    '惊': '驚',
    '护': '護',
    '显': '顯',
    '灵': '靈',
    '爱': '愛',
    '笔': '筆',
    '画': '畫',
    '节': '節',
    '叶': '葉',
    '号': '號',
    '语': '語',
    '贝': '貝',
    '风': '風',
    '飞': '飛',
    '饭': '飯',
    '馆': '館',
    '松': '鬆',
    '咸': '鹹',
    '面': '麵',
  };

  // ==================== OpenCC 简繁转换引擎 ====================

  /// 预加载简繁转换引擎（对应原项目 Line 21-23: preLoad）
  ///
  /// [async] 是否异步加载
  /// [transTypes] 转换类型列表（TransType.traditionalToSimple 或 TransType.simpleToTraditional）
  ///
  /// flutter_open_chinese_convert 使用原生平台插件，无需手动初始化转换器，
  /// 此方法保留以对齐原项目接口，仅执行一次空转换以预热原生引擎。
  static Future<void> preLoad(bool async, List<TransType> transTypes) async {
    try {
      // 预热：执行一次空转换以加载原生引擎
      for (final transType in transTypes) {
        switch (transType) {
          case TransType.traditionalToSimple:
            await ChineseConverter.convert('', T2S());
            break;
          case TransType.simpleToTraditional:
            await ChineseConverter.convert('', S2T());
            break;
        }
      }

      // 如果是繁体转简体，需要修复字典
      if (transTypes.contains(TransType.traditionalToSimple)) {
        fixT2sDict();
      }
    } catch (e) {
      // 预加载失败不影响后续使用
    }
  }

  /// 卸载简繁转换引擎（对应原项目 Line 25-27: unLoad）
  static void unLoad(List<TransType> transTypes) {
    // flutter_open_chinese_convert 使用原生平台插件，无需手动卸载
    // 保留接口以对齐原项目
  }

  /// 修复繁体转简体字典（对应原项目 Line 29-49: fixT2sDict）
  ///
  /// 功能：加载排除列表，避免某些词汇被错误转换
  static void fixT2sDict() {
    if (_fixed) return; // 已经修复过，不再重复
    _fixed = true;
    // 排除列表在 convert 时通过 _applyExcludeList 处理
  }

  /// 繁体转简体（使用 flutter_open_chinese_convert 完整实现）
  ///
  /// 对应原项目 ChineseUtils.t2s()
  ///
  /// 在转换前应用排除列表：排除列表中的词汇不做繁简转换，
  /// 只对非排除部分进行转换（对应原项目 loadExcludeDict 的行为）
  static Future<String> t2sConvert(String traditional) async {
    if (traditional.isEmpty) return traditional;

    if (!_fixed) {
      fixT2sDict();
    }

    try {
      return await _applyExcludeList(traditional);
    } catch (e) {
      // 降级到同步字表转换
      return _applyExcludeListSync(traditional);
    }
  }

  /// 简体转繁体（使用 flutter_open_chinese_convert 完整实现）
  ///
  /// 对应原项目 ChineseUtils.s2t()
  static Future<String> s2tConvert(String simplified) async {
    if (simplified.isEmpty) return simplified;

    try {
      return await ChineseConverter.convert(simplified, S2T());
    } catch (e) {
      // 降级到同步字表转换
      return _convertChinese(simplified, _simplifiedToTraditional);
    }
  }

  /// 应用排除列表（对应原项目 fixT2sDict 中 loadExcludeDict 的行为）
  ///
  /// 排除列表中的词汇不做繁简转换，只对非排除部分进行转换。
  /// 实现方式：用排除列表中的词汇分割文本，只对非排除部分调用 ChineseConverter.convert，
  /// 排除词汇保持原样拼接回去。
  ///
  /// [text] 原始繁体文本
  /// 返回转换后的简体文本（排除词汇保持原样）
  static Future<String> _applyExcludeList(String text) async {
    if (text.isEmpty) return text;

    if (!_fixed) {
      // 未加载排除列表，直接转换全部
      return await ChineseConverter.convert(text, T2S());
    }

    // 构建排除词汇正则表达式（按长度降序，确保最长匹配优先）
    final sortedExclude = _excludeList.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final excludePattern = RegExp(
      sortedExclude.map(RegExp.escape).join('|'),
    );
    final matches = excludePattern.allMatches(text).toList();

    if (matches.isEmpty) {
      // 没有排除词汇，直接转换全部
      return await ChineseConverter.convert(text, T2S());
    }

    // 按排除词汇分割文本，只转换非排除部分
    final buffer = StringBuffer();
    int lastEnd = 0;

    for (final match in matches) {
      // 转换排除词之前的部分
      if (match.start > lastEnd) {
        final part = text.substring(lastEnd, match.start);
        buffer.write(await ChineseConverter.convert(part, T2S()));
      }
      // 排除词保持原样
      buffer.write(match.group(0)!);
      lastEnd = match.end;
    }

    // 转换最后一段非排除部分
    if (lastEnd < text.length) {
      buffer.write(
        await ChineseConverter.convert(text.substring(lastEnd), T2S()),
      );
    }

    return buffer.toString();
  }

  /// 应用排除列表（同步版本，使用字表映射转换）
  ///
  /// 逻辑与 [_applyExcludeList] 相同，但使用同步的 [_convertChinese] 进行转换，
  /// 用于无法使用异步的场景（如 [t2s] 同步方法，受 Dart 语言限制）
  static String _applyExcludeListSync(String text) {
    if (text.isEmpty) return text;

    if (!_fixed) {
      // 未加载排除列表，直接转换全部
      return _convertChinese(text, _traditionalToSimplified);
    }

    // 构建排除词汇正则表达式（按长度降序，确保最长匹配优先）
    final sortedExclude = _excludeList.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final excludePattern = RegExp(
      sortedExclude.map(RegExp.escape).join('|'),
    );
    final matches = excludePattern.allMatches(text).toList();

    if (matches.isEmpty) {
      // 没有排除词汇，直接转换全部
      return _convertChinese(text, _traditionalToSimplified);
    }

    // 按排除词汇分割文本，只转换非排除部分
    final buffer = StringBuffer();
    int lastEnd = 0;

    for (final match in matches) {
      // 转换排除词之前的部分
      if (match.start > lastEnd) {
        final part = text.substring(lastEnd, match.start);
        buffer.write(_convertChinese(part, _traditionalToSimplified));
      }
      // 排除词保持原样
      buffer.write(match.group(0)!);
      lastEnd = match.end;
    }

    // 转换最后一段非排除部分
    if (lastEnd < text.length) {
      buffer.write(
        _convertChinese(text.substring(lastEnd), _traditionalToSimplified),
      );
    }

    return buffer.toString();
  }

  /// 排除列表（对应原项目 Line 31-47）
  ///
  /// 这些词汇在繁简转换时不应被转换（如地区惯用语、专有名词等）
  static const List<String> excludeList = _excludeList;
}
