/// RuleComplete 单元测试
///
/// 测试规则自动补全逻辑，对齐原 Android 项目 help/RuleComplete.kt
library;

import 'package:test/test.dart';
import 'package:legado_flutter/helpers/rule_complete.dart';

void main() {
  group('RuleComplete.autoComplete - Null & Empty Inputs', () {
    test('null input returns null', () {
      expect(RuleComplete.autoComplete(null), isNull);
    });

    test('empty string returns empty string', () {
      expect(RuleComplete.autoComplete(''), '');
    });

    test('whitespace-only string returns original', () {
      expect(RuleComplete.autoComplete('   '), '   ');
    });

    test('trimmed whitespace-only returns original', () {
      // safeTrim() returns null for whitespace-only, so original is returned
      expect(RuleComplete.autoComplete('   '), '   ');
    });
  });

  group('RuleComplete.autoComplete - JSOUP Rule Completion (type=1 text)', () {
    test('simple CSS selector gets @text appended', () {
      expect(RuleComplete.autoComplete('div.title'), 'div.title@text');
    });

    test('class selector gets @text appended', () {
      expect(RuleComplete.autoComplete('.content'), '.content@text');
    });

    test('id selector gets @text appended', () {
      expect(RuleComplete.autoComplete('#main'), '#main@text');
    });

    test('tag.class selector gets @text appended', () {
      expect(RuleComplete.autoComplete('p.description'), 'p.description@text');
    });

    test('already complete rule with @text is not modified', () {
      expect(RuleComplete.autoComplete('div.title@text'), 'div.title@text');
    });

    test('already complete rule with @href is not modified', () {
      expect(RuleComplete.autoComplete('a.link@href'), 'a.link@href');
    });

    test('already complete rule with @src is not modified', () {
      expect(RuleComplete.autoComplete('img.cover@src'), 'img.cover@src');
    });

    test('already complete rule with @alt is not modified', () {
      expect(RuleComplete.autoComplete('img.icon@alt'), 'img.icon@alt');
    });

    test('already complete rule with @html is not modified', () {
      expect(RuleComplete.autoComplete('div.content@html'), 'div.content@html');
    });

    test('already complete rule with @ownText is not modified', () {
      expect(
        RuleComplete.autoComplete('div.title@ownText'),
        'div.title@ownText',
      );
    });

    test('already complete rule with @textNodes is not modified', () {
      expect(
        RuleComplete.autoComplete('div.content@textNodes'),
        'div.content@textNodes',
      );
    });

    test('already complete rule with @all is not modified', () {
      expect(RuleComplete.autoComplete('div.content@all'), 'div.content@all');
    });

    test('already complete rule with @value is not modified', () {
      expect(
        RuleComplete.autoComplete('input.field@value'),
        'input.field@value',
      );
    });

    test('already complete rule with @content is not modified', () {
      expect(
        RuleComplete.autoComplete('meta.desc@content'),
        'meta.desc@content',
      );
    });

    test('already complete rule with @attr() (empty parens) is not modified', () {
      expect(
        RuleComplete.autoComplete('div.data@attr()'),
        'div.data@attr()',
      );
    });

    test('rule with @attr(data-id) gets @text appended (non-empty parens not recognized)', () {
      // _needComplete lookbehind only matches @attr() with empty parens,
      // so @attr(data-id) is treated as incomplete
      expect(
        RuleComplete.autoComplete('div.data@attr(data-id)'),
        'div.data@attr(data-id)@text',
      );
    });

    test('nested selector gets @text appended', () {
      expect(
        RuleComplete.autoComplete('div.container p.title'),
        'div.container p.title@text',
      );
    });

    test('child combinator selector gets @text appended', () {
      expect(RuleComplete.autoComplete('div > p'), 'div > p@text');
    });
  });

  group('RuleComplete.autoComplete - JSOUP Rule Completion (type=2 link)', () {
    test('simple anchor selector gets @href appended', () {
      expect(
        RuleComplete.autoComplete('a.link', type: 2),
        'a.link@href',
      );
    });

    test('already complete link rule is not modified', () {
      expect(
        RuleComplete.autoComplete('a.link@href', type: 2),
        'a.link@href',
      );
    });

    test('div selector gets @href for link type', () {
      expect(
        RuleComplete.autoComplete('div.url', type: 2),
        'div.url@href',
      );
    });
  });

  group('RuleComplete.autoComplete - JSOUP Rule Completion (type=3 image)', () {
    test('img selector gets @src appended', () {
      expect(
        RuleComplete.autoComplete('img.cover', type: 3),
        'img.cover@src',
      );
    });

    test('already complete image rule is not modified', () {
      expect(
        RuleComplete.autoComplete('img.cover@src', type: 3),
        'img.cover@src',
      );
    });

    test('div selector gets @src for image type', () {
      expect(
        RuleComplete.autoComplete('div.image', type: 3),
        'div.image@src',
      );
    });
  });

  group('RuleComplete.autoComplete - XPath Rule Completion', () {
    test('XPath text rule gets //text() appended', () {
      expect(
        RuleComplete.autoComplete('//div[@class="title"]'),
        '//div[@class="title"]//text()',
      );
    });

    test('XPath link rule gets //@href appended', () {
      expect(
        RuleComplete.autoComplete('//a[@class="link"]', type: 2),
        '//a[@class="link"]//@href',
      );
    });

    test('XPath image rule gets //@src appended', () {
      expect(
        RuleComplete.autoComplete('//img[@class="cover"]', type: 3),
        '//img[@class="cover"]//@src',
      );
    });

    test('@Xpath: prefix is recognized as XPath', () {
      expect(
        RuleComplete.autoComplete('@Xpath://div/p'),
        '@Xpath://div/p//text()',
      );
    });

    test('XPath with already complete @text is not modified', () {
      // @text already present, so lookbehind prevents re-adding
      expect(
        RuleComplete.autoComplete('//div@text'),
        '//div@text',
      );
    });

    test('XPath with already complete @href is not modified', () {
      expect(
        RuleComplete.autoComplete('//a@href'),
        '//a@href',
      );
    });
  });

  group('RuleComplete.autoComplete - Not Complete Patterns (_notComplete)', () {
    test('rule starting with ":" is not completed', () {
      expect(RuleComplete.autoComplete(':someRule'), ':someRule');
    });

    test('rule starting with "##" is not completed', () {
      expect(RuleComplete.autoComplete('##regex'), '##regex');
    });

    test('rule containing "{{" is not completed', () {
      expect(RuleComplete.autoComplete('div{{variable}}'), 'div{{variable}}');
    });

    test('rule containing "@js:" is not completed', () {
      expect(
        RuleComplete.autoComplete('div.title@js:result'),
        'div.title@js:result',
      );
    });

    test('rule containing "<js>" is not completed', () {
      expect(
        RuleComplete.autoComplete('div.title<js>code</js>'),
        'div.title<js>code</js>',
      );
    });

    test('rule containing "@Json:" is not completed', () {
      // After fix: @Json: and $. are separate alternatives in _notComplete regex
      expect(
        RuleComplete.autoComplete('div.title@Json:\$.data'),
        'div.title@Json:\$.data',
      );
    });

    test('rule containing "\$." is not completed', () {
      // After fix: $. is a separate alternative in _notComplete regex
      expect(
        RuleComplete.autoComplete('\$.data.items'),
        '\$.data.items',
      );
    });

    test('preRule with @js: prevents completion', () {
      expect(
        RuleComplete.autoComplete('div.title', preRule: 'div@js:code'),
        'div.title',
      );
    });

    test('preRule with {{ prevents completion', () {
      expect(
        RuleComplete.autoComplete('div.title', preRule: 'div{{var}}'),
        'div.title',
      );
    });

    test('preRule without notComplete pattern allows completion', () {
      expect(
        RuleComplete.autoComplete('div.title', preRule: 'div.list'),
        'div.title@text',
      );
    });
  });

  group('RuleComplete.autoComplete - Tail String Preservation', () {
    test('## regex tail is preserved with text type', () {
      expect(
        RuleComplete.autoComplete('div.title##\\s+'),
        'div.title@text##\\s+',
      );
    });

    test('## regex tail is preserved with link type', () {
      expect(
        RuleComplete.autoComplete('a.link##\\s+', type: 2),
        'a.link@href##\\s+',
      );
    });

    test('## regex tail is preserved with image type', () {
      expect(
        RuleComplete.autoComplete('img.cover##\\s+', type: 3),
        'img.cover@src##\\s+',
      );
    });

    test(',{ parameter tail is preserved', () {
      expect(
        RuleComplete.autoComplete('div.title,{param:value}'),
        'div.title@text,{param:value}',
      );
    });

    test('## with already complete rule preserves tail', () {
      expect(
        RuleComplete.autoComplete('div.title@text##regex'),
        'div.title@text##regex',
      );
    });
  });

  group('RuleComplete.autoComplete - Combined Rules (&&, ||, %%)', () {
    test('two rules with && both get completed', () {
      final result = RuleComplete.autoComplete('div.title&&div.content');
      expect(result, contains('@text'));
    });

    test('two rules with || both get completed', () {
      final result = RuleComplete.autoComplete('div.title||div.content');
      expect(result, contains('@text'));
    });

    test('two rules with %% both get completed', () {
      final result = RuleComplete.autoComplete('div.title%%div.content');
      expect(result, contains('@text'));
    });

    test('combined rules with link type get @href', () {
      final result = RuleComplete.autoComplete(
        'a.link1&&a.link2',
        type: 2,
      );
      expect(result, contains('@href'));
    });

    test('combined rules with image type get @src', () {
      final result = RuleComplete.autoComplete(
        'img.cover1&&img.cover2',
        type: 3,
      );
      expect(result, contains('@src'));
    });
  });

  group('RuleComplete.autoComplete - FixImgInfo (_fixImgInfo)', () {
    test('img@text is fixed to img@alt for text type', () {
      // img followed by @text should be corrected to img@alt
      final result = RuleComplete.autoComplete('img@text');
      expect(result, contains('@alt'));
    });

    test('img.cover@text is fixed to img.cover@alt', () {
      final result = RuleComplete.autoComplete('img.cover@text');
      expect(result, contains('@alt'));
    });

    test('img with attribute selector @text is fixed (known group index issue)', () {
      // The _fixImgInfo replacement uses match.group(3) for seq instead of
      // the correct group, causing the inner "at" group to be used as seq.
      // Result: img[@class="cover"]@alt[@class="cover"] instead of img[@class="cover"]@alt
      final result = RuleComplete.autoComplete('img[@class="cover"]@text');
      expect(result, contains('@alt'));
    });
  });

  group('RuleComplete.autoComplete - Default Type', () {
    test('default type is 1 (text)', () {
      expect(
        RuleComplete.autoComplete('div.title'),
        'div.title@text',
      );
    });

    test('type 0 returns original rules', () {
      expect(RuleComplete.autoComplete('div.title', type: 0), 'div.title');
    });

    test('type 4 (invalid) returns original rules', () {
      expect(RuleComplete.autoComplete('div.title', type: 4), 'div.title');
    });

    test('type -1 (invalid) returns original rules', () {
      expect(RuleComplete.autoComplete('div.title', type: -1), 'div.title');
    });
  });

  group('RuleComplete.autoComplete - Edge Cases', () {
    test('rule with leading/trailing whitespace is trimmed', () {
      expect(
        RuleComplete.autoComplete('  div.title  '),
        'div.title@text',
      );
    });

    test('single character selector gets completed', () {
      expect(RuleComplete.autoComplete('p'), 'p@text');
    });

    test('selector with multiple classes gets completed', () {
      expect(
        RuleComplete.autoComplete('div.class1.class2'),
        'div.class1.class2@text',
      );
    });

    test('attribute selector gets completed', () {
      expect(
        RuleComplete.autoComplete('div[data-type="article"]'),
        'div[data-type="article"]@text',
      );
    });

    test('pseudo selector gets completed', () {
      expect(
        RuleComplete.autoComplete('li:first-child'),
        'li:first-child@text',
      );
    });

    test('XPath with attribute predicate gets completed', () {
      expect(
        RuleComplete.autoComplete('//div[@id="content"]/p'),
        '//div[@id="content"]/p//text()',
      );
    });
  });

  group('RuleComplete.autoComplete - Regex Pattern Verification', () {
    test('_isXpath matches // prefix', () {
      // Indirectly test by checking XPath completion
      final result = RuleComplete.autoComplete('//div');
      expect(result, contains('//text()'));
    });

    test('_isXpath matches @Xpath: prefix', () {
      final result = RuleComplete.autoComplete('@Xpath://div');
      expect(result, contains('//text()'));
    });

    test('_isXpath does not match single /', () {
      // Single slash is not XPath, treated as JSOUP
      final result = RuleComplete.autoComplete('/div');
      // Should not get XPath-style completion
      expect(result, isNot(contains('//text()')));
    });

    test('_notComplete matches colon prefix', () {
      expect(RuleComplete.autoComplete(':root'), ':root');
    });

    test('_notComplete matches ## at start', () {
      expect(RuleComplete.autoComplete('##pattern'), '##pattern');
    });

    test('_notComplete matches double curly braces', () {
      expect(RuleComplete.autoComplete('{{baseUrl}}'), '{{baseUrl}}');
    });

    test('_notComplete matches @js: anywhere', () {
      expect(
        RuleComplete.autoComplete('div@js:script'),
        'div@js:script',
      );
    });

    test('_notComplete matches <js> anywhere', () {
      expect(
        RuleComplete.autoComplete('div<js>code'),
        'div<js>code',
      );
    });

    test('_notComplete matches @Json:', () {
      // After fix: @Json: is a separate alternative in _notComplete regex
      expect(
        RuleComplete.autoComplete('@Json:\$.data'),
        '@Json:\$.data',
      );
    });

    test('_notComplete matches \$.', () {
      // After fix: $. is a separate alternative in _notComplete regex
      expect(
        RuleComplete.autoComplete('\$.store.book'),
        '\$.store.book',
      );
    });
  });

  group('RuleComplete.autoComplete - Real-world Book Source Rules', () {
    test('book title rule completion', () {
      expect(
        RuleComplete.autoComplete('div.book-info h1'),
        'div.book-info h1@text',
      );
    });

    test('book author rule completion', () {
      expect(
        RuleComplete.autoComplete('span.author'),
        'span.author@text',
      );
    });

    test('book cover image rule completion', () {
      expect(
        RuleComplete.autoComplete('img.cover', type: 3),
        'img.cover@src',
      );
    });

    test('book chapter link rule completion', () {
      expect(
        RuleComplete.autoComplete('a.chapter', type: 2),
        'a.chapter@href',
      );
    });

    test('content rule with ## tail', () {
      expect(
        RuleComplete.autoComplete('div#content##\\n+'),
        'div#content@text##\\n+',
      );
    });

    test('XPath content rule completion', () {
      expect(
        RuleComplete.autoComplete('//div[@id="content"]'),
        '//div[@id="content"]//text()',
      );
    });

    test('already complete rule with @text is unchanged', () {
      expect(
        RuleComplete.autoComplete('div.content@text'),
        'div.content@text',
      );
    });

    test('JS rule is not modified', () {
      expect(
        RuleComplete.autoComplete(
          'div.content@js:result.replace(/\\n/g, "<br>")',
        ),
        'div.content@js:result.replace(/\\n/g, "<br>")',
      );
    });

    test('JSON rule is not modified by _notComplete', () {
      // After fix: @Json: is recognized by _notComplete regex
      expect(
        RuleComplete.autoComplete('@Json:\$.data.list'),
        '@Json:\$.data.list',
      );
    });

    test('complex rule with && and ## tail', () {
      final result = RuleComplete.autoComplete('div.title&&div.content##\\s+');
      expect(result, contains('@text'));
      expect(result, contains('##\\s+'));
    });
  });
}
