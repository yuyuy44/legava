import 'package:test/test.dart';
import 'package:legava/utils/java_regex.dart';
import 'package:legava/utils/regex_extensions.dart';

/// 期望值全部来自本机 JDK（D:\DevEnv\Java\jdk-25）的 `Pattern.compile(...).find()`
/// 实测结果，与 Dart 侧逐条对拍一致（37 条里 33 条一致，剩下 4 条见最下面一组）。
void main() {
  group('JavaRegex - 开头的内联标志', () {
    test('(?i) 忽略大小写', () {
      expect(JavaRegex.compile(r'(?i)abc').firstMatch('xABCy')?.group(0), 'ABC');
      expect(JavaRegex.compile(r'(?i)a.c').firstMatch('zaBcz')?.group(0), 'aBc');
      expect(JavaRegex.compile(r'(?i)abc').firstMatch('xxx'), isNull);
    });

    test('(?s) 点匹配换行', () {
      expect(JavaRegex.compile(r'(?s)a.b').firstMatch('a\nb')?.group(0), 'a\nb');
    });

    test('(?m) 多行', () {
      expect(JavaRegex.compile(r'(?m)^b').firstMatch('a\nb')?.group(0), 'b');
    });

    test('多标志组合 / 连续多个标志组', () {
      expect(JavaRegex.compile(r'(?im)^B').firstMatch('a\nb')?.group(0), 'b');
      expect(JavaRegex.compile(r'(?is)a.b').firstMatch('A\nB')?.group(0), 'A\nB');
      expect(
        JavaRegex.compile(r'(?i)(?s)a.b').firstMatch('A\nB')?.group(0),
        'A\nB',
      );
      expect(JavaRegex.compile(r'(?i)(?m)^b').firstMatch('a\nB')?.group(0), 'B');
    });

    test('(?i-s) 开 i 关 s', () {
      expect(JavaRegex.compile(r'(?i-s)abc').firstMatch('ABC')?.group(0), 'ABC');
      // s 被关掉，`.` 不匹配换行
      expect(JavaRegex.compile(r'(?i-s)a.b').firstMatch('A\nB'), isNull);
    });

    test('(?-i) 关掉一个本来就关着的标志', () {
      expect(JavaRegex.compile(r'(?-i)abc').firstMatch('ABC'), isNull);
      expect(JavaRegex.compile(r'(?-i)abc').firstMatch('abc')?.group(0), 'abc');
      // 先关再开，最后是开
      expect(
        JavaRegex.compile(r'(?-i)(?i)abc').firstMatch('ABC')?.group(0),
        'ABC',
      );
    });

    test('(?U) 与 (?u) 映射到 unicode 模式', () {
      expect(JavaRegex.compile(r'(?U)\w+').firstMatch('zabcz')?.group(0), 'zabcz');
      expect(JavaRegex.compile(r'(?u)Ä').firstMatch('zäz'), isNull);
    });

    test('只有标志、没有 pattern 时匹配空串', () {
      expect(JavaRegex.compile(r'(?i)').firstMatch('')?.group(0), '');
    });

    test('标志与分组、分支共存', () {
      expect(
        JavaRegex.compile(r'(?i)(abc)|(def)').firstMatch('zDEFz')?.group(0),
        'DEF',
      );
      expect(JavaRegex.compile(r'(?i)a|b').firstMatch('zBz')?.group(0), 'B');
      expect(
        JavaRegex.compile(r'(?i)[a-z]+').firstMatch('ABC')?.group(0),
        'ABC',
      );
    });

    test('贴近真实书源规则的写法', () {
      expect(
        JavaRegex.compile(r'(?i)第(.*?)章').firstMatch('第ABC章')?.group(0),
        '第ABC章',
      );
      expect(
        JavaRegex.compile(r'(?i)\.(mobi|azw3)$').firstMatch('x.MOBI')?.group(0),
        '.MOBI',
      );
      expect(
        JavaRegex.compile(r'(?s)<div>.*?</div>').firstMatch('<div>a\nb</div>')
            ?.group(0),
        '<div>a\nb</div>',
      );
      expect(
        JavaRegex.compile(r'''(?i)<IMG[^>]*SRC=["']([^"']*)''')
            .firstMatch('<img src="A.png"')
            ?.group(1),
        'A.png',
      );
    });
  });

  group('JavaRegex - 初始标志（对应 Pattern.compile 的第二个参数）', () {
    test('multiLine: true（TXT 目录规则）', () {
      expect(
        JavaRegex.compile(r'^\s*第(.*)', multiLine: true)
            .firstMatch('a\n第一章')
            ?.group(1),
        '一章',
      );
      expect(JavaRegex.compile(r'^b', multiLine: true).firstMatch('a\nb')?.group(0),
          'b');
      // 不带初始 multiLine 时 `^` 只匹配开头
      expect(JavaRegex.compile(r'^b').firstMatch('a\nb'), isNull);
    });
  });

  group('JavaRegex - Dart 原生支持的作用域标志', () {
    test('(?i:...) / (?-i:...) / (?im:...) 与 Java 语义一致', () {
      expect(JavaRegex.compile(r'(?i:a)b').firstMatch('AB'), isNull);
      expect(JavaRegex.compile(r'(?i:a)b').firstMatch('zAbz')?.group(0), 'Ab');
      expect(JavaRegex.compile(r'(?i:abc)').firstMatch('xAbC')?.group(0), 'AbC');
      expect(JavaRegex.compile(r'(?-i:abc)').firstMatch('ABC'), isNull);
      expect(JavaRegex.compile(r'(?im:^b)').firstMatch('a\nB')?.group(0), 'B');
    });
  });

  group(r'JavaRegex - \p{...} 属性转义', () {
    test('用到 \\p{} 时启用 unicode 模式', () {
      expect(JavaRegex.compile(r'(?i)\p{P}').firstMatch('a，b')?.group(0), '，');
    });

    test('\\p{} 与 unicode 模式冲突时退回，不抛异常', () {
      // `}` 是 unicode 模式不允许的字面量，此时退回非 unicode：
      // 保住"能编译"，\p{} 退化成字面量（与改动前一致）
      expect(JavaRegex.tryCompile(r'\p{P}}'), isNotNull);
    });
  });

  group('JavaRegex - 已知能力边界（与原项目不一致，明确记在这里）', () {
    test('(?x) 注释模式：Dart 无对应能力，按非法正则处理', () {
      // Java: Pattern.compile("(?x)a b c") 能匹配 "abc"
      expect(JavaRegex.tryCompile(r'(?x)a b c'), isNull);
    });

    test('出现在中间的标志：Dart 无法表达作用域，按非法正则处理', () {
      // Java: "abc(?i)def" 匹配 "abcDEF"；"(?i)abc(?-i)def" 不匹配 "ABCDEF"
      expect(JavaRegex.tryCompile(r'abc(?i)def'), isNull);
      expect(JavaRegex.tryCompile(r'(?i)abc(?-i)def'), isNull);
    });

    test('(?q) 非法标志：Java 与 Dart 都报错', () {
      expect(JavaRegex.tryCompile(r'(?q)abc'), isNull);
    });

    test('Java 默认 (?i) 只认 ASCII 大小写，Dart 是 Unicode 感知', () {
      // 实测 JDK 25：(?i)ä 匹配不到 Ä；Dart 的 caseSensitive:false 能匹配到。
      // 这是 Dart RegExp 的能力差异，无法在本层消除，只记不修。
      expect(JavaRegex.compile(r'(?i)ä').firstMatch('zÄz')?.group(0), 'Ä');
    });
  });

  group('JavaRegex.matches - 对应 Kotlin 的 str.matches(regex)（整串匹配）', () {
    // 原项目写的是 `url.matches(it.toRegex())`，Kotlin 的 matches 要求**整串**匹配；
    // Dart 的 RegExp.hasMatch 是"找得到"（对应 Java 的 find()），语义不一样。
    // 下面的期望值全部用 JDK 的 Matcher.matches() 实测过。
    test('整串匹配才算，包含不算', () {
      expect(JavaRegex.matches('abc', r'abc'), true);
      expect(JavaRegex.matches('xabcx', r'abc'), false);
      expect(JavaRegex.matches('abcd', r'abc'), false);
      expect(JavaRegex.matches('a1b', r'[0-9]+'), false);
    });

    test('末尾换行不会被行尾锚点吃掉', () {
      expect(JavaRegex.matches('abc', r'^abc$'), true);
      // Java: Pattern.compile("abc$").matcher("abc\n").matches() == false
      expect(JavaRegex.matches('abc\n', r'abc$'), false);
    });

    test('与内联标志配合', () {
      expect(JavaRegex.matches('ABC', r'(?i)abc'), true);
      expect(JavaRegex.matches('xABCx', r'(?i)abc'), false);
      expect(JavaRegex.matches('HTTPS://A.COM/x', r'(?i)https?://.*'), true);
      expect(JavaRegex.matches('a\nb', r'(?s).*'), true);
    });

    test('贴近 bookUrlPattern / RSS 黑白名单的写法', () {
      expect(JavaRegex.matches('https://a.com/x/y', r'https?://a\.com/.*'), true);
      expect(JavaRegex.matches('https://a.com/x/y', r'https?://a\.com'), false);
      expect(JavaRegex.matches('https://a.com/book/1', r'.*book.*'), true);
      expect(JavaRegex.matches('第一章 abc', r'第.*章'), false);
      expect(JavaRegex.matches('第一章', r'第.*章'), true);
    });

    test('空 pattern 匹配空串', () {
      expect(JavaRegex.matches('', ''), true);
    });

    test('matches 抛异常、tryMatches 返回 false', () {
      expect(() => JavaRegex.matches('aa', r'a{2,1}'), throwsA(isFormatException));
      expect(JavaRegex.tryMatches('aa', r'a{2,1}'), false);
    });
  });

  group('JavaRegex.expandReplacement - 对应 Java 的 appendReplacement', () {
    // 期望值全部用 JDK 25 的 Matcher.appendReplacement 实测（17 条全一致）。
    // Dart 的 String.replaceAll(Pattern, String) **不解释** $1，必须显式展开。
    String apply(String pattern, String input, String replacement) {
      return input.replaceAllMapped(
        RegExp(pattern),
        (m) => JavaRegex.expandReplacement(replacement, m),
      );
    }

    test(r'$1 等捕获组回引', () {
      expect(apply(r'第(.)章', '第A章', '章\$1'), '章A');
      expect(apply(r'(\d+)-(\d+)', '12-34', r'$2/$1'), '34/12');
      expect(apply(r'a(b)c', 'abc', r'$1$1'), 'bb');
      expect(apply(r'a(b)c', 'abc', r'$0!'), 'abc!');
      expect(apply(r'第(.*?)章', '第A章 第B章', r'<$1>'), '<A> <B>');
    });

    test('未参与匹配的组展开成空串', () {
      expect(apply(r'(a)|(b)', 'b', r'[$1|$2]'), '[|b]');
    });

    test('命名分组', () {
      expect(apply(r'a(?<x>b)c', 'abc', r'[${x}]'), '[b]');
    });

    test(r'\ 转义下一个字符', () {
      // Java: "\$1" 得到字面量 $1；"\n" 得到 n，不是换行
      expect(apply(r'a(b)c', 'abc', r'\$1'), r'$1');
      expect(apply(r'a(b)c', 'abc', r'\n'), 'n');
      expect(apply(r'a(b)c', 'abc', r'\\$1'), r'\b');
    });

    test(r'没有 $ 时原样返回', () {
      expect(apply(r'a(b)c', 'abc', '50%'), '50%');
    });

    test('贪心吃数字，但只在组号有效时继续', () {
      // 只有 1 个组，所以 $12 按 $1 + 字面 "2" 处理
      expect(apply(r'a(b)c', 'abc', r'$12'), 'b2');
    });

    test('非法组引用抛 FormatException（Java 抛 IAE / IOOBE）', () {
      // `$$` 在 Java 里**不是**字面 $，而是非法组引用
      expect(() => apply(r'a(b)c', 'abc', r'x$$y'), throwsA(isFormatException));
      expect(() => apply(r'a(b)c', 'abc', r'$99'), throwsA(isFormatException));
      expect(() => apply(r'a(b)c', 'abc', r'$x'), throwsA(isFormatException));
      expect(() => apply(r'a(b)c', 'abc', r'$'), throwsA(isFormatException));
      expect(() => apply(r'(\d+)-(\d+)', '12-34', r'${2}/${1}'),
          throwsA(isFormatException));
    });
  });

  group('JavaRegex.quoteReplacement - 对应 Java 的 Matcher.quoteReplacement', () {
    test('转义 \\ 与 \$', () {
      expect(JavaRegex.quoteReplacement(r'$1'), r'\$1');
      expect(JavaRegex.quoteReplacement(r'a\b'), r'a\\b');
      // quote 之后再展开，得到原字符串
      expect(
        'abc'.replaceAllMapped(
          RegExp(r'a(b)c'),
          (m) => JavaRegex.expandReplacement(JavaRegex.quoteReplacement(r'$1'), m),
        ),
        r'$1',
      );
    });
  });

  group('RegexExtensions.replaceSync - 替换规则本体（同步，支持 @js: 与 \$1）', () {
    // 非 @js: 分支的期望值已用等价副本探针跑通（10/10）；@js: 分支需要真机验证
    //（本机 flutter 不可用，正则扩展间接依赖 Flutter，跑不了 dart run）。
    test(r'展开 $1 等回引', () {
      expect(RegexExtensions.replaceSync('第A章', RegExp(r'第(.)章'), '章\$1'),
          '章A');
      expect(
        RegexExtensions.replaceSync('12-34', RegExp(r'(\d+)-(\d+)'), r'$2/$1'),
        '34/12',
      );
      expect(
        RegexExtensions.replaceSync(
          '第一章\n第二章',
          RegExp(r'第(.{1,3})章'),
          r'<$1>',
        ),
        '<一>\n<二>',
      );
    });

    test('无匹配时原样返回', () {
      expect(RegexExtensions.replaceSync('abc', RegExp(r'zzz'), r'$1'), 'abc');
    });

    test('未匹配的部分要原样保留', () {
      expect(
        RegexExtensions.replaceSync('a1b2c3', RegExp(r'(\d)'), r'[$1]'),
        'a[1]b[2]c[3]',
      );
    });

    test('零宽匹配不会死循环', () {
      expect(RegexExtensions.replaceSync('abc', RegExp(r''), 'X'), 'XaXbXcX');
    });

    test(r'\ 转义与未参与匹配的组', () {
      expect(RegexExtensions.replaceSync('abc', RegExp(r'a(b)c'), r'\$1'), r'$1');
      expect(
        RegexExtensions.replaceSync('b', RegExp(r'(a)|(b)'), r'[$1|$2]'),
        '[|b]',
      );
    });

    test('非法回引抛异常（由调用方按原项目 catch 语义处理）', () {
      expect(
        () => RegexExtensions.replaceSync('abc', RegExp(r'a(b)c'), r'x$$y'),
        throwsA(isFormatException),
      );
    });
  });

  group('JavaRegex - 非法正则', () {
    test('compile 抛异常，tryCompile 返回 null', () {
      expect(() => JavaRegex.compile(r'a{2,1}'), throwsA(isFormatException));
      expect(JavaRegex.tryCompile(r'a{2,1}'), isNull);
      expect(JavaRegex.tryCompile(r'(?'), isNull);
    });
  });

  group('JavaRegex - 不改变没有内联标志的规则', () {
    test('普通规则照原样编译', () {
      final re = JavaRegex.compile(r'abc');
      expect(re.pattern, 'abc');
      expect(re.isCaseSensitive, true);
      expect(re.isDotAll, false);
      expect(re.isMultiLine, false);
      expect(re.firstMatch('ABC'), isNull);
    });

    test('(?:...) 非捕获组不被误当成标志', () {
      expect(JavaRegex.compile(r'(?:abc)').pattern, '(?:abc)');
      expect(JavaRegex.compile(r'(?=a)bc').pattern, '(?=a)bc');
      expect(JavaRegex.compile(r'(?<=a)bc').pattern, '(?<=a)bc');
    });
  });
}
