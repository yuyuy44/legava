/// ChineseUtils 测试
///
/// 覆盖的是**真正被使用的**同步路径：
/// - [ChineseUtils.t2s] / [ChineseUtils.s2t]：被 `book_chapter.dart`（章节标题显示）、
///   `book_chapter_list.dart`（目录）、`js_extensions.dart`（书源 JS）调用，是热路径。
/// - 中文字符判定系列。
///
/// 不覆盖 `t2sConvert` / `s2tConvert` / `preLoad`：它们走
/// `flutter_open_chinese_convert` 的原生通道，属于集成测试范畴。
///
/// **为什么期望值是"部分转换"（如 電腦→电腦）**：同步版是异步原生转换不可用时的
/// 回退实现，只带一张常用字表（各约 90 条），字表里没有的字原样保留。
/// 完整转换请用异步的 [ChineseUtils.t2sConvert]。这里的断言记录的是**真实行为**，
/// 不是"理想结果"——字表补全时这些用例需要同步更新。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/chinese_utils.dart';

void main() {
  group('t2s —— 同步繁转简', () {
    test('常用字按字表转换', () {
      expect(ChineseUtils.t2s('這個'), '这个');
      expect(ChineseUtils.t2s('什麼'), '什么');
      expect(ChineseUtils.t2s('這個是什麼'), '这个是什么');
      expect(ChineseUtils.t2s('一個人'), '一个人');
    });

    test('字表缺字时原样保留（回退实现的固有行为）', () {
      // '電'→'电' 在表里，'腦' 不在，因此只转一半
      expect(ChineseUtils.t2s('電腦'), '电腦');
      // '網' 不在表里，整词不变
      expect(ChineseUtils.t2s('網路'), '網路');
    });

    test('非中文与空串原样返回', () {
      expect(ChineseUtils.t2s('abc'), 'abc');
      expect(ChineseUtils.t2s(''), '');
    });
  });

  group('s2t —— 同步简转繁', () {
    test('常用字按字表转换', () {
      expect(ChineseUtils.s2t('这个'), '這個');
      expect(ChineseUtils.s2t('什么'), '什麼');
      expect(ChineseUtils.s2t('这是什么'), '這是什麼');
      expect(ChineseUtils.s2t('一个人'), '一個人');
    });

    test('字表缺字时原样保留', () {
      // '电'→'電' 在表里（转），'脑' 不在（留）=> '電脑'
      //
      // ⚠️ 别和上面 t2s 的 '电脑'→'电腦' 看串：两串都是「一个简一个繁」，
      // 只是**谁被转了**不同——t2s 转的是第一个字，s2t 转的也是第一个字，
      // 但输入/输出的简繁位置正好相反。字形太近，改这里时请对着字表核。
      expect(ChineseUtils.s2t('电脑'), '電脑');
    });

    test('非中文与空串原样返回', () {
      expect(ChineseUtils.s2t('abc'), 'abc');
      expect(ChineseUtils.s2t(''), '');
    });
  });

  group('排除列表', () {
    // 排除列表来自原项目 ChineseUtils.kt 的 loadExcludeDict：
    // 这些地区惯用词/专有名词不应被繁简转换。
    test('排除词本身保持繁体', () {
      expect(ChineseUtils.t2s('機械人'), '機械人');
      expect(ChineseUtils.t2s('馬鈴薯'), '馬鈴薯');
      expect(ChineseUtils.t2s('純文字檔案'), '純文字檔案');
      // 含 ASCII 的排除词同样命中
      expect(ChineseUtils.t2s('奇幻魔法Melody'), '奇幻魔法Melody');
    });

    test('排除词之外的部分照常转换', () {
      // 排除词在尾部
      expect(ChineseUtils.t2s('這個機械人'), '这个機械人');
      // 排除词在头部
      expect(ChineseUtils.t2s('機械人和電腦'), '機械人和电腦');
      // 排除词在中间
      expect(ChineseUtils.t2s('我愛吃馬鈴薯'), '我爱吃馬鈴薯');
      expect(ChineseUtils.t2s('一個馬鈴薯'), '一个馬鈴薯');
    });

    test('列表与原项目一致', () {
      // 已与原项目 ChineseUtils.kt 的 excludeList 逐词比对过（112 词，
      // 双向无差异，含原项目里重复出现的"菲林"）。这里只锁长度与首尾，
      // 防止将来有人增删时无意识地偏离原项目。
      expect(ChineseUtils.excludeList.length, 112);
      expect(ChineseUtils.excludeList.first, '槃');
      expect(ChineseUtils.excludeList.last, '列支敦斯登');
      expect(ChineseUtils.excludeList, contains('馬鈴薯'));
      expect(ChineseUtils.excludeList, contains('機械人'));
    });
  });

  group('isChineseChar', () {
    test('基本汉字与常见非汉字', () {
      expect(ChineseUtils.isChineseChar('中'), isTrue);
      expect(ChineseUtils.isChineseChar('a'), isFalse);
      expect(ChineseUtils.isChineseChar('1'), isFalse);
      expect(ChineseUtils.isChineseChar('，'), isFalse); // 全角标点不算
      expect(ChineseUtils.isChineseChar(''), isFalse);
    });

    test('CJK 基本区边界', () {
      expect(ChineseUtils.isChineseChar('一'), isTrue); // U+4E00
      expect(ChineseUtils.isChineseChar('鿿'), isTrue); // U+9FFF
    });

    test('CJK 扩展 A 区', () {
      expect(ChineseUtils.isChineseChar('㐀'), isTrue); // U+3400
    });

    test('已知边界：扩展 B 区判不出来', () {
      // 实现用 codeUnitAt(0)，对 U+20000 及以上（UTF-16 代理对）拿到的是高位
      // 代理项 0xD840，落在三段范围之外，因此返回 false。
      // 与 extractChinese / removeChinese 的行为一致（代理对两半都判 false，
      // 不会被拆坏），罕见字场景下不影响结果，故保持现状。
      expect(ChineseUtils.isChineseChar('\u{20000}'), isFalse);
    });
  });

  group('containsChinese / extractChinese / removeChinese', () {
    test('中英数混排', () {
      expect(ChineseUtils.containsChinese('abc中文123'), isTrue);
      expect(ChineseUtils.extractChinese('abc中文123'), '中文');
      expect(ChineseUtils.removeChinese('abc中文123'), 'abc123');
    });

    test('无中文', () {
      expect(ChineseUtils.containsChinese('abc123'), isFalse);
      expect(ChineseUtils.extractChinese('abc123'), '');
      expect(ChineseUtils.removeChinese('abc123'), 'abc123');
      // 全角标点不算中文，因此会被 removeChinese 保留
      expect(ChineseUtils.containsChinese('a，b'), isFalse);
      expect(ChineseUtils.removeChinese('a，b'), 'a，b');
    });

    test('纯中文与空串', () {
      expect(ChineseUtils.containsChinese('中文'), isTrue);
      expect(ChineseUtils.extractChinese('中文'), '中文');
      expect(ChineseUtils.removeChinese('中文'), '');
      expect(ChineseUtils.containsChinese(''), isFalse);
      expect(ChineseUtils.extractChinese(''), '');
      expect(ChineseUtils.removeChinese(''), '');
    });
  });

  group('生命周期方法', () {
    test('fixT2sDict 可重复调用', () {
      // 内部有 _fixed 短路，重复调用不应改变后续转换结果
      final before = ChineseUtils.t2s('這個機械人');
      ChineseUtils.fixT2sDict();
      expect(ChineseUtils.t2s('這個機械人'), before);
    });

    test('unLoad 是空实现且不抛异常', () {
      // 对齐原项目接口：flutter_open_chinese_convert 无需手动卸载
      expect(() => ChineseUtils.unLoad(TransType.values), returnsNormally);
    });
  });
}
