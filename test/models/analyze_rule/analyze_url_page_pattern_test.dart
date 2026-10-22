import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';

import '../../helpers/test_setup.dart';

/// URL 分页占位符（对齐上游 `pagePattern = <(.*?)>`）
///
/// 上游 `<...>` 内是**任意内容**，按 `,` 拆分后取第 page 项：
/// `/tongren/<,index_{{page}}.html>` 表示第 1 页是 `/tongren/`、
/// 第 2 页起是 `/tongren/index_2.html`。
/// 此前只识别 `<1,2,3>`，上述写法会原样保留 `<` `>`（被编码成
/// %3C/%3E）→ 404。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  String urlOf(String mUrl, int page) =>
      AnalyzeUrl(mUrl: mUrl, page: page, baseUrl: '').ruleUrl;

  group('<,xxx> 形式（常见于「首页 + index_N」站点）', () {
    test('第 1 页取空串（目录首页）', () {
      expect(
        urlOf('/tongren/<,index_{{page}}.html>', 1),
        '/tongren/',
      );
    });

    test('第 2 页取后半段，且 {{page}} 已替换', () {
      expect(
        urlOf('/tongren/<,index_{{page}}.html>', 2),
        '/tongren/index_2.html',
      );
    });

    test('超出条目数时取最后一项', () {
      expect(
        urlOf('/tongren/<,index_{{page}}.html>', 9),
        '/tongren/index_9.html',
      );
    });
  });

  group('纯数字列表仍可用', () {
    test('<1,2,3> 按页取', () {
      expect(urlOf('/a/<1,2,3>.html', 2), '/a/2.html');
      expect(urlOf('/a/<1,2,3>.html', 5), '/a/3.html');
    });

    test('{{1,2,3}} 兼容扩展', () {
      expect(urlOf('/a/{{1,2,3}}.html', 3), '/a/3.html');
      expect(urlOf('/a/{{1,2,3}}.html', 7), '/a/3.html');
    });
  });

  group('多组占位符', () {
    test('两组都替换', () {
      expect(urlOf('/a/<x,y>/<p,q>', 2), '/a/y/q');
    });
  });

  group('真实书源「同人小说」的发现页地址', () {
    // explore_url: 同人小说::/tongren/<,index_{{page}}.html>
    const mUrl = '/tongren/<,index_{{page}}.html>';
    const baseUrl = 'https://209.74.105.61';

    test('第 1 页 → /tongren/（不再带 %3C / %3E）', () {
      final analyzeUrl = AnalyzeUrl(mUrl: mUrl, page: 1, baseUrl: baseUrl);
      expect(analyzeUrl.ruleUrl, '/tongren/');
      expect(analyzeUrl.url, 'https://209.74.105.61/tongren/');
    });

    test('第 2 页 → /tongren/index_2.html', () {
      final analyzeUrl = AnalyzeUrl(mUrl: mUrl, page: 2, baseUrl: baseUrl);
      expect(analyzeUrl.ruleUrl, '/tongren/index_2.html');
      expect(analyzeUrl.url, 'https://209.74.105.61/tongren/index_2.html');
    });
  });
}
