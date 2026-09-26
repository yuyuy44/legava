import 'package:test/test.dart';
import 'package:legava/constants/app_pattern.dart';

void main() {
  group('AppPattern', () {
    group('jsPattern', () {
      test('matches @js: prefix', () {
        expect(AppPattern.jsPattern.hasMatch('@js:result.toUpperCase()'), true);
      });

      test('matches <js></js> tags', () {
        expect(AppPattern.jsPattern.hasMatch('<js>result.toUpperCase()</js>'), true);
      });

      test('does not match plain text', () {
        expect(AppPattern.jsPattern.hasMatch('plain text'), false);
      });
    });

    group('expPattern', () {
      test('matches {{...}} expressions', () {
        expect(AppPattern.expPattern.hasMatch('{{key}}'), true);
      });

      test('matches {{page}}', () {
        expect(AppPattern.expPattern.hasMatch('{{page}}'), true);
      });

      test('does not match single braces', () {
        expect(AppPattern.expPattern.hasMatch('{key}'), false);
      });
    });

    group('imgPattern', () {
      test('matches img tag with src', () {
        expect(AppPattern.imgPattern.hasMatch('<img src="test.jpg">'), true);
      });

      test('matches img tag with single quotes', () {
        expect(AppPattern.imgPattern.hasMatch("<img src='test.jpg'>"), true);
      });

      test('does not match non-img tags', () {
        expect(AppPattern.imgPattern.hasMatch('<div src="test.jpg">'), false);
      });
    });

    group('dataUriRegex', () {
      test('matches data URI', () {
        expect(AppPattern.dataUriRegex.hasMatch('data:image/png;base64,abc123'), true);
      });

      test('does not match http URL', () {
        expect(AppPattern.dataUriRegex.hasMatch('https://example.com/image.png'), false);
      });
    });

    group('nameRegex', () {
      test('matches author info in name', () {
        expect(AppPattern.nameRegex.hasMatch('书名 作者：张三'), true);
      });

      test('matches 作者 suffix in name', () {
        // nameRegex: \s+作\s*者.*|\s+\S+\s+著
        // The 著 part requires \s+\S+\s+著 (space + non-space + space + 著)
        expect(AppPattern.nameRegex.hasMatch('书名 张三 著'), true);
      });

      test('does not match clean name', () {
        expect(AppPattern.nameRegex.hasMatch('书名'), false);
      });
    });

    group('authorRegex', () {
      test('matches 作者：prefix', () {
        expect(AppPattern.authorRegex.hasMatch('作者：张三'), true);
      });

      test('matches 作者: prefix', () {
        expect(AppPattern.authorRegex.hasMatch('作者:张三'), true);
      });

      test('matches 著 suffix', () {
        // authorRegex: ^\s*作\s*者[:：\s]+|\s+著
        // The 著 part requires \s+著 (space before 著)
        expect(AppPattern.authorRegex.hasMatch(' 张三 著'), true);
      });
    });

    group('fileNameRegex', () {
      test('matches illegal filename characters', () {
        expect(AppPattern.fileNameRegex.hasMatch('file<>name'), true);
      });

      test('matches dot', () {
        expect(AppPattern.fileNameRegex.hasMatch('file.name'), true);
      });

      test('does not match clean filename', () {
        expect(AppPattern.fileNameRegex.hasMatch('filename'), false);
      });
    });

    group('splitGroupRegex', () {
      test('matches comma', () {
        expect(AppPattern.splitGroupRegex.hasMatch('a,b'), true);
      });

      test('matches semicolon', () {
        expect(AppPattern.splitGroupRegex.hasMatch('a;b'), true);
      });

      test('matches Chinese comma', () {
        expect(AppPattern.splitGroupRegex.hasMatch('a，b'), true);
      });

      test('matches Chinese semicolon', () {
        expect(AppPattern.splitGroupRegex.hasMatch('a；b'), true);
      });
    });

    group('titleNumPattern', () {
      test('matches 第X章 format', () {
        expect(AppPattern.titleNumPattern.hasMatch('第一章'), true);
      });

      test('matches 第1章 format', () {
        expect(AppPattern.titleNumPattern.hasMatch('第1章'), true);
      });

      test('does not match without 章', () {
        expect(AppPattern.titleNumPattern.hasMatch('第一回'), false);
      });
    });

    group('rnRegex', () {
      test('matches \\r\\n', () {
        expect(AppPattern.rnRegex.hasMatch('hello\r\nworld'), true);
      });

      test('matches \\n', () {
        expect(AppPattern.rnRegex.hasMatch('hello\nworld'), true);
      });
    });

    group('bookFileRegex', () {
      test('matches .txt extension', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.txt'), true);
      });

      test('matches .epub extension', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.epub'), true);
      });

      test('matches .pdf extension', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.pdf'), true);
      });

      test('matches .mobi extension', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.mobi'), true);
      });

      test('case insensitive', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.TXT'), true);
      });

      test('does not match .docx', () {
        expect(AppPattern.bookFileRegex.hasMatch('book.docx'), false);
      });
    });

    group('archiveFileRegex', () {
      test('matches .zip', () {
        expect(AppPattern.archiveFileRegex.hasMatch('archive.zip'), true);
      });

      test('matches .rar', () {
        expect(AppPattern.archiveFileRegex.hasMatch('archive.rar'), true);
      });

      test('matches .7z', () {
        expect(AppPattern.archiveFileRegex.hasMatch('archive.7z'), true);
      });
    });

    group('spaceRegex', () {
      test('matches whitespace', () {
        expect(AppPattern.spaceRegex.hasMatch('hello world'), true);
      });

      test('does not match no whitespace', () {
        expect(AppPattern.spaceRegex.hasMatch('helloworld'), false);
      });
    });

    // 这两条正则用的是 Java/Kotlin 的 Unicode 属性转义 \p{P} 等。
    // Dart 的 RegExp 默认**不支持** \p{...}，且不报错——\p{P} 会被当成字面量
    // p{P}，于是永远匹配不到标点（静默给错结果）。必须传 unicode: true。
    // 期望值已用 JDK 逐字符核对（BMP 内 \p{P} 628 个、\p{C} 7940 个、
    // \p{Z} 19 个、\p{S} 3854 个，Java 与 Dart 双向零差异）。
    group('bdRegex（Unicode 标点）', () {
      test('匹配中文标点', () {
        expect(AppPattern.bdRegex.hasMatch('，。'), true);
      });

      test('匹配英文标点', () {
        expect(AppPattern.bdRegex.hasMatch('!?'), true);
      });

      test('不匹配字母与汉字', () {
        expect(AppPattern.bdRegex.hasMatch('abc'), false);
        expect(AppPattern.bdRegex.hasMatch('中'), false);
      });
    });

    group('notReadAloudRegex（不发音段落）', () {
      test('纯标点/空白段落要判为不发音', () {
        expect(AppPattern.notReadAloudRegex.hasMatch('，。'), true);
        expect(AppPattern.notReadAloudRegex.hasMatch('...'), true);
        expect(AppPattern.notReadAloudRegex.hasMatch('  '), true);
        expect(AppPattern.notReadAloudRegex.hasMatch('　'), true); // 全角空格 U+3000
      });

      test('有实义内容的段落不判为不发音', () {
        expect(AppPattern.notReadAloudRegex.hasMatch('正文内容'), false);
        expect(AppPattern.notReadAloudRegex.hasMatch('abc'), false);
      });

      test('数字字符 ① 属 \\p{N} 不是标点', () {
        expect(AppPattern.notReadAloudRegex.hasMatch('①'), false);
      });
    });
  });
}
