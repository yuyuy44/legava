import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/web_book/book_intro.dart';

/// 书籍简介前缀解析测试（对应上游 BookInfo.kt / showBookIntro）
void main() {
  group('BookIntro.hasPrefix', () {
    test('三种前缀均识别', () {
      expect(BookIntro.hasPrefix('<usehtml><b>x</b></usehtml>'), true);
      expect(BookIntro.hasPrefix('<useweb><h1>x</h1></useweb>'), true);
      expect(BookIntro.hasPrefix('<md># 标题</md>'), true);
    });

    test('前导空白容忍', () {
      expect(BookIntro.hasPrefix('  \n<md># 标题</md>'), true);
    });

    test('普通简介不误判', () {
      expect(BookIntro.hasPrefix('这是一段正常简介'), false);
      expect(BookIntro.hasPrefix('<p>普通HTML</p>'), false);
      expect(BookIntro.hasPrefix(''), false);
    });
  });

  group('BookIntro.parse', () {
    test('usehtml 取出标签内内容', () {
      final intro = BookIntro.parse('<usehtml><p>简介<b>加粗</b></p></usehtml>');
      expect(intro.kind, BookIntroKind.html);
      expect(intro.content, '<p>简介<b>加粗</b></p>');
      expect(intro.isRichText, true);
      expect(intro.collapsible, true);
    });

    test('useweb 取出标签内内容且不参与折叠', () {
      final intro = BookIntro.parse('<useweb><div>网页简介</div></useweb>');
      expect(intro.kind, BookIntroKind.web);
      expect(intro.content, '<div>网页简介</div>');
      expect(intro.collapsible, false);
    });

    test('md 取出标签内内容', () {
      final intro = BookIntro.parse('<md># 标题\n\n正文</md>');
      expect(intro.kind, BookIntroKind.markdown);
      expect(intro.content, '# 标题\n\n正文');
    });

    test('缺闭合标签时按纯文本原样返回', () {
      const raw = '<usehtml><p>没有闭合';
      final intro = BookIntro.parse(raw);
      expect(intro.kind, BookIntroKind.plain);
      expect(intro.content, raw);
    });

    test('标签内为空时按纯文本原样返回', () {
      const raw = '<md></md>';
      final intro = BookIntro.parse(raw);
      expect(intro.kind, BookIntroKind.plain);
      expect(intro.content, raw);
    });

    test('普通文本原样返回 plain', () {
      final intro = BookIntro.parse('普通简介，无前缀');
      expect(intro.kind, BookIntroKind.plain);
      expect(intro.content, '普通简介，无前缀');
      expect(intro.isRichText, false);
    });

    test('空值与 null 安全', () {
      expect(BookIntro.parse('').kind, BookIntroKind.plain);
      expect(BookIntro.parse(null).content, '');
    });

    test('内容中含标签时按最后一个 < 定位闭合标签', () {
      final intro = BookIntro.parse('<md>见 <b>说明</b> 内容</md>');
      expect(intro.kind, BookIntroKind.markdown);
      expect(intro.content, '见 <b>说明</b> 内容');
    });
  });
}
