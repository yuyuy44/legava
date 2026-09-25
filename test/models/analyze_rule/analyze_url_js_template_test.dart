import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';
import '../../helpers/test_setup.dart';

/// URL 模板 `{{...}}` 调用 jsLib 函数
///
/// 书源常把 URL 写成 `{{qmTag(1,570,page,-99,-99,0)}}` 这类模板，
/// 按官方规则说明，`{{}}` 内没有规则标志时**当作 JS 执行**。
/// 而求值发生在 AnalyzeUrl 的同步 JS 引擎里——该引擎原先既不加载 jsLib
/// 也没有 Packages 兼容层，导致 "qmTag is not defined"，
/// 表现为发现页标签点了打不开。
const _jsLib = r'''
  var QM_BC = 'https://api-bc.wtzw.com';
  function qmMd5(s) {
    var b = Packages.java.security.MessageDigest.getInstance('MD5')
        .digest(new Packages.java.lang.String(s).getBytes('UTF-8'));
    var h = '';
    for (var i = 0; i < b.length; i++) {
      var x = (b[i] & 0xff).toString(16);
      h += (x.length < 2 ? '0' : '') + x;
    }
    return h;
  }
  function qmTag(gender, tid, page) {
    var p = {gender: gender, page: page, tag_id: tid};
    p.sign = qmMd5('gender=' + gender + 'tag_id=' + tid);
    return QM_BC + '/api/v4/tag/index?gender=' + gender +
        '&page=' + page + '&tag_id=' + tid + '&sign=' + p.sign;
  }
''';

void main() {
  // QuickJS 原生库不在加载路径时**不抛异常、只返回空串**，
  // 表现为"业务逻辑断言失败"甚至更奇怪的崩溃（见 rule_analyzer 的越界），
  // 排查方向会被带偏。凡是要跑 JS 的测试都必须先 setupDllPath。
  setUpAll(setupDllPath);

  test('{{qmTag(...)}} 能解析为完整 URL', () {
    final source = BookSource();
    source.bookSourceUrl = 'https://api-bc.wtzw.com';
    source.jsLib = _jsLib;

    final analyzeUrl = AnalyzeUrl(
      mUrl: '{{qmTag(1,570,page)}}',
      page: 1,
      source: source,
    );

    // 不应是报错信息
    expect(analyzeUrl.url, isNot(contains('not defined')));
    expect(analyzeUrl.url, startsWith('https://api-bc.wtzw.com/api/v4/tag/index?'));
    expect(analyzeUrl.url, contains('tag_id=570'));
    expect(analyzeUrl.url, contains('page=1'));
    // jsLib 里经 Packages 计算的 MD5 签名
    expect(analyzeUrl.url, contains('sign='));
  });
}
