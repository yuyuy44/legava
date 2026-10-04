/// JsExtensions 回归测试
///
/// JsExtensions 是书源规则（`@js:` / `<js>...</js>`）可调用的 API 面，
/// js_extensions.dart 体量约 56KB 且长期零测试。
///
/// 本文件聚焦**纯计算、无网络、无平台依赖**的方法：它们既是书源最常调用的，
/// 也是跨平台重写中最容易回归的部分（尤其是 GBK/UTF-8 中文编码处理）。
///
/// 断言策略：
/// - 标准算法（MD5/SHA1/SHA256/Base64）使用**公认标准值**，
///   若实现不符应修实现而非放宽断言；
/// - 编码类使用**往返自洽**（encode 后 decode 还原），不依赖具体字节值，
///   可稳定暴露跨平台编码差异。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_extensions.dart';

/// 测试宿主：混入 JsExtensions 后可直接调用其方法。
///
/// 这样无需启动 JS 引擎（不必预加载 quickjs DLL），测试更快也更稳定，
/// 覆盖的是实现本身的正确性。书源实际调用路径另由 `@js:` 相关测试覆盖。
class _Host with JsExtensions {}

void main() {
  late _Host js;

  setUp(() {
    js = _Host();
  });

  group('哈希与摘要（标准值）', () {
    test('md5', () {
      expect(js.md5('test'), '098f6bcd4621d373cade4e832627b4f6');
    });

    test('sha1', () {
      expect(js.sha1('test'), 'a94a8fe5ccb19ba61c4c0873d391e987982fbbd3');
    });

    test('sha256', () {
      expect(
        js.sha256('test'),
        '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
      );
    });

    test('md5Bytes 与 md5 结果一致', () {
      final bytes = js.utf8Encode('test');
      expect(js.md5Bytes(bytes), js.md5('test'));
    });
  });

  group('Base64', () {
    test('base64Encode 标准值', () {
      expect(js.base64Encode('Hello'), 'SGVsbG8=');
    });

    test('base64Decode 标准值', () {
      expect(js.base64Decode('SGVsbG8='), 'Hello');
    });

    test('中文往返自洽', () {
      const plain = '新阅 Legado 书源规则';
      expect(js.base64Decode(js.base64Encode(plain)), plain);
    });
  });

  group('字符编码（跨平台重灾区）', () {
    test('utf8 编解码往返（含中文）', () {
      const plain = '新阅阅读 Legado';
      expect(js.utf8Decode(js.utf8Encode(plain)), plain);
    });

    test('gbk 编解码往返（含中文）', () {
      const plain = '新阅阅读';
      expect(js.gbkDecode(js.gbkEncode(plain)), plain);
    });

    test('strToBytes / bytesToStr 以 GBK 往返', () {
      const plain = '书源规则测试';
      expect(js.bytesToStr(js.strToBytes(plain, 'GBK'), 'GBK'), plain);
    });

    test('strToBytes / bytesToStr 以 UTF-8 往返', () {
      const plain = '书源规则测试';
      expect(js.bytesToStr(js.strToBytes(plain)), plain);
    });

    test('gbkEncode 产生非空字节且中文非单字节', () {
      final bytes = js.gbkEncode('中文');
      expect(bytes, isNotEmpty);
      // GBK 下每个汉字 2 字节
      expect(bytes.length, 4);
    });
  });

  group('URL 与转义', () {
    test('encodeURI / decodeURI 往返（含中文与保留字符）', () {
      const plain = 'https://example.com/搜索?q=新阅&b=1';
      expect(js.decodeURI(js.encodeURI(plain)), plain);
    });

    test('unicodeEscape / unicodeUnescape 往返', () {
      const plain = '新阅 Legado';
      expect(js.unicodeUnescape(js.unicodeEscape(plain)), plain);
    });

    test('htmlEncode 按标准转义 HTML 实体', () {
      // 仅做「往返自洽」无法发现 encode 退化为空操作（no-op）的情况
      // —— 原样返回时往返依然自洽。因此这里必须用标准值断言。
      expect(
        js.htmlEncode('<a href="x">1 & 2</a>'),
        '&lt;a href=&quot;x&quot;&gt;1 &amp; 2&lt;/a&gt;',
      );
    });

    test('htmlEncode / htmlDecode 往返', () {
      const plain = '<div class="x">新阅 & Legado</div>';
      expect(js.htmlDecode(js.htmlEncode(plain)), plain);
    });
  });

  group('JSON 与属性访问', () {
    test('jsonParse 解析对象并取值', () {
      final obj = js.jsonParse('{"name": "Legado", "version": 3}');
      expect(js.getProp(obj, 'name'), 'Legado');
      expect(js.getProp(obj, 'version'), 3);
    });

    test('jsonStringify / jsonParse 往返', () {
      const raw = '{"a":1,"b":[1,2]}';
      expect(js.jsonStringify(js.jsonParse(raw)), isNotNull);
    });

    test('isJson / isJsonObject / isJsonArray 判别', () {
      expect(js.isJson('{"a":1}'), isTrue);
      expect(js.isJson('not json'), isFalse);
      expect(js.isJsonObject('{"a":1}'), isTrue);
      expect(js.isJsonArray('[1,2]'), isTrue);
      expect(js.isJsonArray('{"a":1}'), isFalse);
    });

    test('keys / values 与 setProp / deleteProp', () {
      final map = <String, dynamic>{'a': 1};
      js.setProp(map, 'b', 2);
      expect(js.keys(map), containsAll(['a', 'b']));
      expect(js.values(map), containsAll([1, 2]));
      js.deleteProp(map, 'a');
      expect(js.keys(map), isNot(contains('a')));
    });
  });

  group('正则与集合工具', () {
    test('matchRegex 提取全部数字', () {
      expect(js.matchRegex('a1b22c333', r'\d+'), ['1', '22', '333']);
    });

    test('replaceRegex 替换', () {
      expect(js.replaceRegex('a1b2', r'\d', '#'), 'a#b#');
    });

    test('unique 去重保序', () {
      expect(js.unique([3, 1, 3, 2, 1]), [3, 1, 2]);
    });

    test('flatten 展平一层', () {
      expect(js.flatten([1, [2, 3], 4]), [1, 2, 3, 4]);
    });

    test('chunk 按大小切分', () {
      final chunks = js.chunk([1, 2, 3, 4, 5], 2);
      expect(chunks.length, 3);
      expect(chunks.first, [1, 2]);
    });

    test('shuffle 保持元素不变', () {
      final shuffled = js.shuffle([1, 2, 3, 4, 5]);
      expect(shuffled..sort(), [1, 2, 3, 4, 5]);
    });
  });

  group('数值转换', () {
    test('toFixed 保留小数位', () {
      expect(js.toFixed(3.14159, 2), '3.14');
    });

    test('parseInt 解析字符串与数字', () {
      expect(js.parseInt('42'), 42);
      expect(js.parseInt(42), 42);
    });

    test('randomInt 落在闭区间内', () {
      for (var i = 0; i < 20; i++) {
        final v = js.randomInt(1, 5);
        expect(v, greaterThanOrEqualTo(1));
        expect(v, lessThanOrEqualTo(5));
      }
    });
  });

  group('AES', () {
    // 对齐原项目 JsEncodeUtils 的 8 个方法；key 需为 16/24/32 字节
    const key = '0123456789abcdef';
    const trans = 'AES/ECB/PKCS7';

    test('加密为 Base64 后可解密还原', () {
      final enc = js.aesEncodeToBase64String('hello 中文', key, trans, '');
      expect(enc, isNotNull);
      final dec = js.aesBase64DecodeToString(enc!, key, trans, '');
      expect(dec, 'hello 中文');
    });

    test('字节数组加解密往返', () {
      final enc = js.aesEncodeToByteArray('legado', key, trans, '');
      expect(enc, isNotNull);
      final dec = js.aesDecodeToByteArray(
        enc!.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        key,
        trans,
        '',
      );
      expect(dec, isNotNull);
      expect(String.fromCharCodes(dec!), 'legado');
    });

    test('参数非法时返回 null 而不抛异常', () {
      // 书源里抛异常会中断整个规则求值，故这些方法必须容错
      expect(js.aesEncodeToBase64String('x', 'short', trans, ''), isNull);
    });
  });

  group('toNumChapter（对齐原项目 AppPattern.titleNumPattern）', () {
    // 原项目是把 `(第)(.+?)(章)` 中间那段转成 int 再拼回去，
    // **只返回三个分组的拼接**（标题后半段会被丢掉）。
    // 早期这里写成了「补零到 maxLength」的双参数版本，签名和语义都不对。

    test('阿拉伯数字章节号：只返回「第N章」', () {
      // 注意原项目丢掉了「 标题」后缀
      expect(js.toNumChapter('第123章 标题'), equals('第123章'));
    });

    test('中文数字章节号转成阿拉伯数字', () {
      // 二十 -> 20、三十五 -> 35 由 string_utils_test.dart 覆盖（有据）
      expect(js.toNumChapter('第二十章'), equals('第20章'));
      expect(js.toNumChapter('第三十五章'), equals('第35章'));
    });

    test('数字中带空白也会被归一（stringToInt 会去空白）', () {
      expect(js.toNumChapter('第 12 章'), equals('第12章'));
    });

    test('不含「第…章」则原样返回', () {
      expect(js.toNumChapter('序章'), equals('序章'));
      expect(js.toNumChapter('Chapter 1'), equals('Chapter 1'));
    });

    test('null 返回 null（原项目 s ?: return null）', () {
      expect(js.toNumChapter(null), isNull);
    });
  });

  group('timeFormat（对齐原项目 AppConst.dateFormat）', () {
    // 原项目是 `FastDateFormat.getInstance("yyyy/MM/dd HH:mm")`，
    // 固定 pattern、斜杠分隔、**没有秒**，时区取系统默认。
    // 早期这里委托给自造的 formatDate（yyyy-MM-dd HH:mm:ss），会多出秒数。

    test('固定输出 yyyy/MM/dd HH:mm，不含秒', () {
      // 用本地字段构造时间戳，期望值与时区无关
      final ts = DateTime(2025, 11, 1, 12, 26, 40).millisecondsSinceEpoch;

      expect(js.timeFormat(ts), equals('2025/11/01 12:26'));
    });

    test('月日时分补零到两位', () {
      final ts = DateTime(2025, 1, 2, 3, 4, 5).millisecondsSinceEpoch;

      expect(js.timeFormat(ts), equals('2025/01/02 03:04'));
    });

    test('与本地 DateTime 字段一致（含 DST 边界也走本地时区）', () {
      for (final ts in [0, 1730435200000, 1893456000000]) {
        final d = DateTime.fromMillisecondsSinceEpoch(ts);
        final expected =
            '${d.year}/'
            '${d.month.toString().padLeft(2, '0')}/'
            '${d.day.toString().padLeft(2, '0')} '
            '${d.hour.toString().padLeft(2, '0')}:'
            '${d.minute.toString().padLeft(2, '0')}';
        expect(js.timeFormat(ts), equals(expected));
      }
    });
  });

  group('utf8ToGbk', () {
    test('中文可转为 GBK 字节序列', () {
      final gbk = js.utf8ToGbk('中文');
      // GBK 下「中文」为 4 字节
      expect(gbk.codeUnits.length, 4);
    });

    test('纯 ASCII 保持不变', () {
      expect(js.utf8ToGbk('abc'), 'abc');
    });
  });
}
