/// 规则解析器
///
/// 通用的规则切分处理，用于解析书源规则
///
/// 支持XPath、JSONPath、CSS选择器等规则的分割和组合
library;

import '../../utils/app_i18n.dart'; // AppI18n

/// 规则解析器
class RuleAnalyzer {
  final String _queue; // 被处理字符串
  int _pos = 0; // 当前处理到的位置
  int _start = 0; // 当前处理字段的开始
  int _startX = 0; // 当前规则的开始

  List<String> _rule = []; // 分割出的规则列表
  int _step = 0; // 分割字符的长度
  String elementsType = ''; // 当前分割字符串

  final bool _code; // 是否为代码模式（使用代码平衡组）

  /// 构造函数
  ///
  /// [data] 规则字符串
  /// [_code] 是否为代码模式（true使用代码平衡组，false使用规则平衡组）
  RuleAnalyzer(String data, {this._code = false}) : _queue = data;

  /// 修剪当前规则之前的"@"或者空白符
  void trim() {
    if (_queue[_pos] == '@' || _queue.codeUnitAt(_pos) < '!'.codeUnitAt(0)) {
      _pos++;
      while (_pos < _queue.length &&
          (_queue[_pos] == '@' ||
              _queue.codeUnitAt(_pos) < '!'.codeUnitAt(0))) {
        _pos++;
      }
      _start = _pos; // 开始点推移
      _startX = _pos; // 规则起始点推移
    }
  }

  /// 将pos重置为0，方便复用
  void reSetPos() {
    _pos = 0;
    _startX = 0;
  }

  /// 从剩余字串中拉出一个字符串，直到但不包括匹配序列
  ///
  /// [seq] 查找的字符串（区分大小写）
  ///
  /// 返回: 是否找到相应字段
  bool _consumeTo(String seq) {
    _start = _pos; // 将处理到的位置设置为规则起点
    // innerRule 在「括号不平衡」或「规则求值结果为空」时会执行
    // `_pos += inner.length` 跳过起始标志；若该标志正好落在串尾，
    // _pos 就会越过 _queue.length，下一轮 indexOf 直接抛 RangeError。
    // 真实触发场景：`{{qmTag(...)}}` 里的 JS 求值返回空串
    // （例如 QuickJS 原生库没加载、jsLib 里没有这个函数）。
    // indexOf 允许 startIndex == length（此时返回 -1），只有 > length 非法。
    if (_pos > _queue.length) {
      return false;
    }
    final offset = _queue.indexOf(seq, _pos);
    if (offset != -1) {
      _pos = offset;
      return true;
    }
    return false;
  }

  /// 从剩余字串中拉出一个字符串，直到但不包括匹配序列（匹配参数列表中一项即为匹配）
  ///
  /// [seqs] 匹配字符串序列
  ///
  /// 返回: 成功返回true并设置间隔，失败则直接返回false
  bool _consumeToAny(List<String> seqs) {
    var pos = _pos; // 声明新变量记录匹配位置，不更改类本身的位置

    while (pos != _queue.length) {
      for (final s in seqs) {
        if (_queue.startsWith(s, pos)) {
          _step = s.length; // 间隔数
          _pos = pos; // 匹配成功, 同步处理位置到类
          return true; // 匹配就返回 true
        }
      }
      pos++; // 逐个试探
    }
    return false;
  }

  /// 从剩余字串中查找匹配字符的位置
  ///
  /// [seqs] 匹配字符序列
  ///
  /// 返回: 返回匹配位置，未找到返回-1
  int _findToAny(List<String> seqs) {
    var pos = _pos; // 声明新变量记录匹配位置，不更改类本身的位置

    while (pos != _queue.length) {
      for (final s in seqs) {
        if (_queue[pos] == s) return pos; // 匹配则返回位置
      }
      pos++; // 逐个试探
    }
    return -1;
  }

  /// 拉出一个非内嵌代码平衡组，存在转义文本
  ///
  /// [open] 开始字符
  /// [close] 结束字符
  ///
  /// 返回: 是否成功拉出平衡组
  bool _chompCodeBalanced(String open, String close) {
    var pos = _pos; // 声明临时变量记录匹配位置，匹配成功后才同步到类的pos

    var depth = 0; // 嵌套深度
    var otherDepth = 0; // 其他对称符合嵌套深度

    var inSingleQuote = false; // 单引号
    var inDoubleQuote = false; // 双引号

    do {
      if (pos == _queue.length) break;
      final c = _queue[pos++];
      if (c != '\\') {
        // 非转义字符
        if (c == "'" && !inDoubleQuote) {
          inSingleQuote = !inSingleQuote;
        } // 匹配具有语法功能的单引号
        else if (c == '"' && !inSingleQuote) {
          inDoubleQuote = !inDoubleQuote;
        } // 匹配具有语法功能的双引号

        if (inSingleQuote || inDoubleQuote) continue; // 语法单元未匹配结束，直接进入下个循环

        if (c == '[') {
          depth++;
        } // 开始嵌套一层
        else if (c == ']') {
          depth--;
        } // 闭合一层嵌套
        else if (depth == 0) {
          // 处于默认嵌套中的非默认字符不需要平衡，仅depth为0时默认嵌套全部闭合，此字符才进行嵌套
          if (c == open) {
            otherDepth++;
          } else if (c == close) {
            otherDepth--;
          }
        }
      } else {
        pos++;
      }
    } while (depth > 0 || otherDepth > 0); // 拉出一个平衡字串

    if (depth > 0 || otherDepth > 0) {
      return false;
    } else {
      _pos = pos; // 同步位置
      return true;
    }
  }

  /// 拉出一个规则平衡组
  ///
  /// [open] 开始字符
  /// [close] 结束字符
  ///
  /// 返回: 是否成功拉出平衡组
  bool _chompRuleBalanced(String open, String close) {
    var pos = _pos; // 声明临时变量记录匹配位置，匹配成功后才同步到类的pos
    var depth = 0; // 嵌套深度
    var inSingleQuote = false; // 单引号
    var inDoubleQuote = false; // 双引号

    do {
      if (pos == _queue.length) break;
      final c = _queue[pos++];
      if (c == "'" && !inDoubleQuote) {
        inSingleQuote = !inSingleQuote;
      } // 匹配具有语法功能的单引号
      else if (c == '"' && !inSingleQuote) {
        inDoubleQuote = !inDoubleQuote;
      } // 匹配具有语法功能的双引号

      if (inSingleQuote || inDoubleQuote) {
        continue;
      } // 语法单元未匹配结束，直接进入下个循环
      else if (c == '\\') {
        // 不在引号中的转义字符才将下个字符转义
        pos++;
        continue;
      }

      if (c == open) {
        depth++;
      } // 开始嵌套一层
      else if (c == close) {
        depth--;
      } // 闭合一层嵌套
    } while (depth > 0); // 拉出一个平衡字串

    if (depth > 0) {
      return false;
    } else {
      _pos = pos; // 同步位置
      return true;
    }
  }

  /// 拉出平衡组（根据code模式选择）
  bool _chompBalanced(String open, String close) {
    return _code
        ? _chompCodeBalanced(open, close)
        : _chompRuleBalanced(open, close);
  }

  /// 分割规则
  ///
  /// 解决jsonPath自带的"&&"和"||"与阅读的规则冲突，以及规则正则或字符串中包含"&&"、"||"、"%%"、"@"导致的冲突
  ///
  /// [splits] 分隔符列表
  ///
  /// 返回: 分割后的规则列表
  List<String> splitRule(List<String> splits) {
    if (splits.isEmpty) return [_queue.substring(_startX)];

    if (splits.length == 1) {
      elementsType = splits[0]; // 设置分割字串
      if (!_consumeTo(elementsType)) {
        _rule.add(_queue.substring(_startX));
        return _rule;
      } else {
        _step = elementsType.length; // 设置分隔符长度
        return _splitRuleNext();
      } // 递归匹配
    } else if (!_consumeToAny(splits)) {
      // 未找到分隔符
      _rule.add(_queue.substring(_startX));
      return _rule;
    }

    final end = _pos; // 记录分隔位置
    _pos = _start; // 重回开始，启动另一种查找

    do {
      final st = _findToAny(['[', '(']); // 查找筛选器位置

      if (st == -1) {
        _rule = [_queue.substring(_startX, end)]; // 压入分隔的首段规则到数组

        elementsType = _queue.substring(end, end + _step); // 设置组合类型
        _pos = end + _step; // 跳过分隔符

        while (_consumeTo(elementsType)) {
          // 循环切分规则压入数组
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step; // 跳过分隔符
        }

        _rule.add(_queue.substring(_pos)); // 将剩余字段压入数组末尾

        return _rule;
      }

      if (st > end) {
        // 先匹配到st，表明分隔字串不在选择器中，将选择器前分隔字串分隔的字段依次压入数组

        _rule = [_queue.substring(_startX, end)]; // 压入分隔的首段规则到数组

        elementsType = _queue.substring(end, end + _step); // 设置组合类型
        _pos = end + _step; // 跳过分隔符

        while (_consumeTo(elementsType) && _pos < st) {
          // 循环切分规则压入数组
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step; // 跳过分隔符
        }

        if (_pos > st) {
          _startX = _start;
          return _splitRuleNext(); // 首段已匹配,但当前段匹配未完成,调用二段匹配
        } else {
          // 执行到此，证明后面再无分隔字符
          _rule.add(_queue.substring(_pos)); // 将剩余字段压入数组末尾
          return _rule;
        }
      }

      _pos = st; // 位置推移到筛选器处
      final next = _queue[_pos] == '[' ? ']' : ')'; // 平衡组末尾字符

      if (!_chompBalanced(_queue[_pos], next)) {
        throw Exception(AppI18n.tFormat('rule_not_balanced', [_queue.substring(0, _start)]));
      } // 拉出一个筛选器,不平衡则报错
    } while (end > _pos);

    _start = _pos; // 设置开始查找筛选器位置的起始位置

    return splitRule(splits); // 递归调用首段匹配
  }

  /// 二段匹配
  List<String> _splitRuleNext() {
    final end = _pos; // 记录分隔位置
    _pos = _start; // 重回开始，启动另一种查找

    do {
      final st = _findToAny(['[', '(']); // 查找筛选器位置

      if (st == -1) {
        _rule.add(_queue.substring(_startX, end)); // 压入分隔的首段规则到数组
        _pos = end + _step; // 跳过分隔符

        while (_consumeTo(elementsType)) {
          // 循环切分规则压入数组
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step; // 跳过分隔符
        }

        _rule.add(_queue.substring(_pos)); // 将剩余字段压入数组末尾

        return _rule;
      }

      if (st > end) {
        // 先匹配到st，表明分隔字串不在选择器中，将选择器前分隔字串分隔的字段依次压入数组

        _rule.add(_queue.substring(_startX, end)); // 压入分隔的首段规则到数组
        _pos = end + _step; // 跳过分隔符

        while (_consumeTo(elementsType) && _pos < st) {
          // 循环切分规则压入数组
          _rule.add(_queue.substring(_start, _pos));
          _pos += _step; // 跳过分隔符
        }

        if (_pos > st) {
          _startX = _start;
          return _splitRuleNext(); // 首段已匹配,但当前段匹配未完成,调用二段匹配
        } else {
          // 执行到此，证明后面再无分隔字符
          _rule.add(_queue.substring(_pos)); // 将剩余字段压入数组末尾
          return _rule;
        }
      }

      _pos = st; // 位置推移到筛选器处
      final next = _queue[_pos] == '[' ? ']' : ')'; // 平衡组末尾字符

      if (!_chompBalanced(_queue[_pos], next)) {
        throw Exception(AppI18n.tFormat('rule_not_balanced', [_queue.substring(0, _start)]));
      } // 拉出一个筛选器,不平衡则报错
    } while (end > _pos);

    _start = _pos; // 设置开始查找筛选器位置的起始位置

    if (!_consumeTo(elementsType)) {
      _rule.add(_queue.substring(_startX));
      return _rule;
    } else {
      return _splitRuleNext();
    } // 递归匹配
  }

  /// 替换内嵌规则
  ///
  /// [inner] 起始标志，如{$.
  /// [startStep] 不属于规则部分的前置字符长度
  /// [endStep] 不属于规则部分的后置字符长度
  /// [fr] 查找到内嵌规则时，用于解析的函数
  ///
  /// 返回: 替换后的字符串
  String innerRule(
    String inner, {
    int startStep = 1,
    int endStep = 1,
    required String? Function(String) fr,
  }) {
    final st = StringBuffer();

    while (_consumeTo(inner)) {
      // 拉取成功返回true，pos后移相应位置，否则返回false
      final posPre = _pos; // 记录consumeTo匹配位置
      if (_chompBalanced('{', '}')) {
        final frv = fr(_queue.substring(posPre + startStep, _pos - endStep));
        if (frv != null && frv.isNotEmpty) {
          st.write(
            _queue.substring(_startX, posPre) + frv,
          ); // 压入内嵌规则前的内容，及内嵌规则解析得到的字符串
          _startX = _pos; // 记录下次规则起点
          continue; // 获取内容成功，继续选择下个内嵌规则
        }
      }
      _pos += inner.length; // 拉出字段不平衡，inner只是个普通字串，跳到此inner后继续匹配
    }

    if (_startX == 0) {
      return '';
    } else {
      st.write(_queue.substring(_startX));
      return st.toString();
    }
  }

  /// 替换内嵌规则（通用版本）
  ///
  /// [startStr] 开始字符串
  /// [endStr] 结束字符串
  /// [fr] 查找到内嵌规则时，用于解析的函数
  ///
  /// 返回: 替换后的字符串
  String innerRuleGeneric(
    String startStr,
    String endStr,
    String? Function(String) fr,
  ) {
    final st = StringBuffer();
    while (_consumeTo(startStr)) {
      // 拉取成功返回true，pos后移相应位置
      _pos += startStr.length; // 跳过开始字符串
      final posPre = _pos; // 记录consumeTo匹配位置
      if (_consumeTo(endStr)) {
        final frv = fr(_queue.substring(posPre, _pos));
        st.write(
          _queue.substring(_startX, posPre - startStr.length) + (frv ?? ''),
        ); // 压入内嵌规则前的内容，及内嵌规则解析得到的字符串
        _pos += endStr.length; // 跳过结束字符串
        _startX = _pos; // 记录下次规则起点
      }
    }

    if (_startX == 0) {
      return _queue;
    } else {
      st.write(_queue.substring(_startX));
      return st.toString();
    }
  }
}
