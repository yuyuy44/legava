import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/js_error_reporter.dart';

/// JS 错误诊断（默认关闭，由「其他设置 → JS 错误详情」开启）
///
/// 关闭时 `_logJsError` 只输出引擎原文；开启后由本类生成附加信息：
/// 【1】栈帧定位（`<eval>:行:列` → 回显该行源码）
/// 【2】缺函数判定（这个函数在 jsLib / 规则里到底有没有定义）
/// 【3】排查方向  【4】本次执行的规则片段
void main() {
  const stack =
      'TypeError: not a function\n'
      '    at HG_md5 (<eval>:41:98)\n'
      '    at HG_md5p (<eval>:144:86)\n'
      '    at <anonymous> (<input>:1:135)';

  // 复刻番茄系 jsLib 的第 41 行（列 98 落在 HG_jb( 上）
  const hgMd5Line =
      "function HG_md5(u8){var d=Packages.java.security.MessageDigest"
      ".getInstance('MD5');d.update(HG_jb(u8));return HG_j2u(d.digest());}";

  List<String> libWith({bool defineHgJb = false}) {
    final lines = List<String>.generate(
      200,
      (i) => 'var filler${i + 1} = ${i + 1};',
    );
    if (defineHgJb) lines[29] = 'function HG_jb(bytes){return bytes;}';
    lines[40] = hgMd5Line;
    return lines;
  }

  test('出错行回显 + 判定：jsLib 里没有 HG_jb 的定义', () {
    final text = JsErrorReporter.enhance(stack, jsLib: libWith().join('\n'));

    expect(text, isNotNull);
    expect(text, contains('位置: HG_md5 <eval>:41:98'));
    expect(text, contains('d.update(HG_jb(u8))'));
    expect(text, contains('找不到 HG_jb 的定义'));
  });

  test('出错行回显 + 判定：HG_jb 在 jsLib 第 30 行有定义', () {
    final text = JsErrorReporter.enhance(
      stack,
      jsLib: libWith(defineHgJb: true).join('\n'),
    );

    expect(text, contains('HG_jb 在jsLib第 30 行有定义'));
  });

  test('<input> 帧回显规则脚本对应行', () {
    final text = JsErrorReporter.enhance(
      'TypeError: not a function\n    at <anonymous> (<input>:1:36)',
      script: 'result = FV_explore(undefined)',
    );
    expect(text, contains('位置: <anonymous> <input>:1:36'));
    expect(text, contains('result = FV_explore(undefined)'));
  });

  test('没有 jsLib 时只给位置（不崩）', () {
    final text = JsErrorReporter.enhance(stack);
    expect(text, contains('位置: HG_md5 <eval>:41:98'));
    expect(text, isNot(contains('→')));
  });

  test('not a function 附排查方向 + 规则片段', () {
    final text = JsErrorReporter.enhance(
      'TypeError: not a function',
      script: 'var a = 1;\n  source.getKey();   ',
    );
    expect(text, contains('不存在的函数'));
    expect(text, contains('java.*'));
    expect(text, contains('脚本: var a = 1; source.getKey();'));
  });

  test('脚本过长时截断到 200 字符以内', () {
    final longScript = 'x' * 500;
    final text = JsErrorReporter.enhance('boom', script: longScript) ?? '';
    expect(text, contains('脚本: ${'x' * 200}…'));
    expect(text.contains('x' * 201), isFalse);
  });

  test('没有可补充的信息时返回 null（不产生额外日志）', () {
    expect(JsErrorReporter.enhance('SyntaxError: unexpected token'), isNull);
    expect(
      JsErrorReporter.enhance('SyntaxError: unexpected token', script: '  '),
      isNull,
    );
  });
}
