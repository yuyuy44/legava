import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/analyze_rule/rss_js_actions.dart';
import 'package:legava/models/analyze_rule/rule_data.dart';

import '../../helpers/test_setup.dart';

/// 「小宝库」类订阅源的真实数据
///
/// 特征：source_url 不是 URL（是说明文字），分类 URL 本身编码了全部条目，
/// 列表规则用 `<js>` 从 **baseUrl**（而非响应体）里解析出条目。
const String kBaseUrl =
    'https://pan.miaogongzi.net/【https://cdn.jsdelivr.net/gh/mgz0227/meowcloud/icon.png】《meow云》◎喵公子推荐网盘◎★'
    'https://mu-jie.cc/musicBox/#/【https://mu-jie.cc/musicBox/assets/logo-512-C3jyh2N_.png】《枫叶音乐盒》◎小众听歌网站◎★'
    'https://panyq.com/【http://img0.baidu.com/it/u=4121863832,2003009236&fm=253&fmt=auto&app=138&f=PNG?w=243&h=243】《盘有圈》◎在线搜索网盘◎★'
    'https://game.hullqin.cn/【https://fe-1255520126.file.myqcloud.com/game/logo-ed8a0a.svg】《桌游合集》◎感谢syiism大佬提供链接◎★'
    'https://oldswf.com/【https://oldswf.com/css/move.gif】《oldswf小游戏》◎无需安装flash即可在线游玩的小游戏站◎★'
    'https://xiangqiai.com/#/【http://i2.hdslb.com/bfs/archive/a01e9ad7c3dfeba358eb53309692291a5a69e942.jpg】《皮卡鱼》◎象棋ai在线分析◎★'
    'https://www.gomocalc.com/#/【https://i0.hdslb.com/bfs/new_dyn/b73761524d7d856a0333c21e1c16d9b51317919181.jpg@.webp】《五子棋计算器》◎gomoku calculator◎★'
    'https://xionghan.online/zhongmei.html【https://xionghan.online/zhongmei-board.png】《中美象棋》◎象棋新玩法◎';

/// 该源的列表规则（`<js>` 段），只依赖 baseUrl
const String kJs = r'''
json=[];
if(baseUrl.match(/★/)){
list=baseUrl.replace(/http.*?wd=\s*/,'').split('★');
for(i in list){
href=list[i].match(/【(.*?)】/)[1];
text=list[i].match(/《(.*?)》/)[1];
intro=list[i].match(/◎(.*?)◎/)[1];
index=list[i].match(/^(\d+、\d+、)/)?list[i].match(/^(\d+、\d+、)/)[1]:list[i].match(/^(.*?)【/)[1]
json.push({text:text,src:href,intro:intro,index:index})
}
}
JSON.stringify(json)''';

const String kBody = '<!doctype html><html><head><meta charset="utf-8" />';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupDllPath();
  });

  /// 复现 RssParserByRule.parseXML 中的 AnalyzeRule 构造方式
  AnalyzeRule rule0() {
    final source = RssSource();
    source.sourceUrl = '堇生整理，内含免费魔法';
    source.sourceName = '小宝库';
    source.sortUrl = kBaseUrl;

    final rule = AnalyzeRule(ruleData: RuleData('', null), source: source);
    rule.setContent(kBody).setBaseUrl(kBaseUrl);
    return rule;
  }

  test('ruleData 为 RuleData 时 JS 仍能正常求值', () async {
    // 解析订阅源**列表**时 ruleData 是 RuleData，既不是 Book 也不是 RssArticle。
    // 曾对任意 ruleData 都注入 book / rssArticle 绑定，而
    // JsonExtensions.encodeCompact 编码失败时返回空串（不抛异常），
    // 拼出 `var rssArticle = ;` 使整个包装脚本语法错误、evalJS 静默返回 null。
    // 表现为：规则含 <js> 的订阅源列表恒为空，且无任何报错。
    final result = await rule0().evalJSAsync(kJs, result: kBody);

    expect(result, isNotNull, reason: 'JS 不应返回 null');
    final str = result.toString();
    expect(str.startsWith('['), isTrue, reason: '应返回 JSON 数组字符串');
    expect(str, contains('meow云'));
    expect(str, contains('中美象棋'));
  });

  test('JS 可读取 baseUrl', () async {
    // 该类源的列表规则从 baseUrl 而非 result 取数，
    // baseUrl 绑定必须可用。
    final result = await rule0().evalJSAsync(r'baseUrl.length');
    expect(int.tryParse(result.toString()), kBaseUrl.length);
  });

  test('jsLib 的 bhost() 可调用 source.getVariable/setVariable', () async {
    // “明月书阁”等订阅源的 jsLib 用 bhost() 选线路：
    //   source.getVariable() 为空 -> checkLatency() -> source.setVariable()
    // source 若只注入 JSON，getVariable/setVariable 都是 undefined，
    // bhost() 直接失败，整条订阅源报“访问网站失败”。
    final source = RssSource()
      ..sourceUrl = 'https://bhost.example.com'
      ..sourceName = 'bhost测试源'
      ..jsLib = r'''
        let hosts = ["https://skybook.pages.dev", "https://skybook.legado1.top"];
        function bhost() {
          const { source, java } = this;
          let host = source.getVariable();
          if (host == "") {
            host = checkLatency(hosts, this);
            source.setVariable(JSON.stringify(host));
            return host[0].host;
          }
          return JSON.parse(host)[0].host;
        }
        function checkLatency(urls, ctx) {
          const { java } = ctx;
          var results = [], count = 0;
          for (var i = 0; i < urls.length; i++) {
            var url = urls[i].startsWith("http") ? urls[i] : "https://" + urls[i];
            try {
              java.toast("检测可用线路：" + (i + 1) + "/" + urls.length);
              var start = Date.now();
              org.jsoup.Jsoup.connect(url)
                .method(org.jsoup.Connection.Method.HEAD)
                .timeout(10000)
                .ignoreHttpErrors(true)
                .execute();
              var end = Date.now();
              var latency = end - start;
              if (latency > 0) count++;
              results.push({host: url, latency: latency});
            } catch (e) {
              java.log(e);
            }
          }
          return results;
        }
      ''';

    final rule = AnalyzeRule(source: source);
    rule.setContent(kBody).setBaseUrl('https://bhost.example.com');

    final first = await rule.evalJSAsync('bhost()');
    expect(first.toString(), 'https://skybook.pages.dev');
    expect(source.getVariable(), contains('skybook.pages.dev'));

    // 第二次应直接读取 source 变量，不再走测速。
    final second = await rule.evalJSAsync('bhost()');
    expect(second.toString(), 'https://skybook.pages.dev');
  });

  test('RSS 作用域注入 java.open（对应上游 RssJsExtensions.open）', () async {
    // 订阅源 jsLib / 跳转拦截 JS 里常用 java.open("login"/"sort"/"rss"/...)
    // 做页面内导航。此前 RSS 作用域没有这个方法，调用直接
    // ReferenceError（被 catch 静默吞掉），表现为「点了没反应」。
    final recorded = <String>[];
    final previous = RssJsActions.instance;
    RssJsActions.instance = _FakeRssJsActions(recorded);
    try {
      await rule0().evalJSAsync(
        'java.open("login", null, null, "https://example.com/rss")',
      );
      // 上游 RssJsExtensions.open 是 Unit（JS 侧 undefined）；
      // _wrapScriptForSyncResult 在 debug 下把它编码成 __LEGADO_NULL__:
      // 标记，_decodeJsStringResult 还原成 null。这是**正常结果**，不是
      // 求值失败，不能拿返回值判空。真正要验证的是调用被转发到
      // RssJsActions（下面两条断言）。
      expect(recorded, hasLength(1), reason: 'java.open 应触发一次导航动作');
      expect(recorded.single, 'login|https://example.com/rss');
    } finally {
      RssJsActions.instance = previous;
    }
  });
}

/// 记录 java.* 导航调用的假实现
class _FakeRssJsActions implements RssJsActions {
  final List<String> recorded;

  _FakeRssJsActions(this.recorded);

  @override
  void searchBook(
    String key, {
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  }) => recorded.add('search|$key');

  @override
  void addBook(String bookUrl) => recorded.add('addBook|$bookUrl');

  @override
  void showPhoto(String src, {String? sourceOrigin}) =>
      recorded.add('showPhoto|$src');

  @override
  void openJava(
    String name, {
    String? url,
    String? title,
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  }) {
    recorded.add('$name|$origin');
  }
}
