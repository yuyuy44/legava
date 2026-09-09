import 'package:test/test.dart';
import 'package:legava_flutter/data/entities/rule/search_rule.dart';
import 'package:legava_flutter/data/entities/rule/explore_rule.dart';
import 'package:legava_flutter/data/entities/rule/explore_kind.dart';
import 'package:legava_flutter/data/entities/rule/book_info_rule.dart';
import 'package:legava_flutter/data/entities/rule/toc_rule.dart';
import 'package:legava_flutter/data/entities/rule/content_rule.dart';
import 'package:legava_flutter/data/entities/rule/review_rule.dart';
import 'package:legava_flutter/data/entities/rule/flex_child_style.dart';
import 'package:legava_flutter/data/entities/rule/book_list_rule.dart';
import 'package:legava_flutter/data/entities/rule/row_ui.dart';

void main() {
  group('SearchRule', () {
    test('default constructor has null fields', () {
      final rule = SearchRule();
      expect(rule.checkKeyWord, isNull);
      expect(rule.bookList, isNull);
      expect(rule.name, isNull);
      expect(rule.author, isNull);
      expect(rule.intro, isNull);
      expect(rule.kind, isNull);
      expect(rule.lastChapter, isNull);
      expect(rule.updateTime, isNull);
      expect(rule.bookUrl, isNull);
      expect(rule.coverUrl, isNull);
      expect(rule.wordCount, isNull);
    });

    test('custom constructor values', () {
      final rule = SearchRule(
        checkKeyWord: 'test',
        bookList: '.book-list',
        name: '.name',
        author: '.author',
        intro: '.intro',
        kind: '.kind',
        lastChapter: '.last-chapter',
        updateTime: '.update-time',
        bookUrl: '.book-url@href',
        coverUrl: '.cover@src',
        wordCount: '.word-count',
      );
      expect(rule.checkKeyWord, 'test');
      expect(rule.bookList, '.book-list');
      expect(rule.name, '.name');
      expect(rule.author, '.author');
      expect(rule.intro, '.intro');
      expect(rule.kind, '.kind');
      expect(rule.lastChapter, '.last-chapter');
      expect(rule.updateTime, '.update-time');
      expect(rule.bookUrl, '.book-url@href');
      expect(rule.coverUrl, '.cover@src');
      expect(rule.wordCount, '.word-count');
    });

    test('copyWith preserves values', () {
      final rule = SearchRule(bookList: '.list', name: '.title');
      final copied = rule.copyWith(name: '.new-title');
      expect(copied.bookList, '.list');
      expect(copied.name, '.new-title');
    });

    test('copyWith without args returns same values', () {
      final rule = SearchRule(bookList: '.list', name: '.title');
      final copied = rule.copyWith();
      expect(copied.bookList, '.list');
      expect(copied.name, '.title');
    });

    test('toJson fromJson round-trip', () {
      final rule = SearchRule(
        checkKeyWord: 'keyword',
        bookList: '.list',
        name: '.name',
        author: '.author',
      );
      final json = rule.toJson();
      final restored = SearchRule.fromJson(json);
      expect(restored.checkKeyWord, rule.checkKeyWord);
      expect(restored.bookList, rule.bookList);
      expect(restored.name, rule.name);
      expect(restored.author, rule.author);
    });

    test('toJson uses correct JSON keys', () {
      final rule = SearchRule(
        checkKeyWord: 'kw',
        lastChapter: '.lc',
        updateTime: '.ut',
        bookUrl: '.bu',
        coverUrl: '.cu',
        wordCount: '.wc',
      );
      final json = rule.toJson();
      expect(json['checkKeyWord'], 'kw');
      expect(json['lastChapter'], '.lc');
      expect(json['updateTime'], '.ut');
      expect(json['bookUrl'], '.bu');
      expect(json['coverUrl'], '.cu');
      expect(json['wordCount'], '.wc');
    });

    test('toString contains key fields', () {
      final rule = SearchRule(checkKeyWord: 'test', bookList: '.list');
      expect(rule.toString(), contains('test'));
      expect(rule.toString(), contains('.list'));
    });
  });

  group('ExploreRule', () {
    test('default constructor has null fields', () {
      final rule = ExploreRule();
      expect(rule.bookList, isNull);
      expect(rule.name, isNull);
      expect(rule.author, isNull);
    });

    test('custom constructor values', () {
      final rule = ExploreRule(
        bookList: '.explore-list',
        name: '.name',
        author: '.author',
        intro: '.intro',
        kind: '.kind',
        lastChapter: '.last',
        updateTime: '.time',
        bookUrl: '.url',
        coverUrl: '.cover',
        wordCount: '.count',
      );
      expect(rule.bookList, '.explore-list');
      expect(rule.name, '.name');
      expect(rule.author, '.author');
    });

    test('implements BookListRule', () {
      final rule = ExploreRule();
      expect(rule, isA<BookListRule>());
    });

    test('copyWith preserves values', () {
      final rule = ExploreRule(bookList: '.list');
      final copied = rule.copyWith(name: '.new-name');
      expect(copied.bookList, '.list');
      expect(copied.name, '.new-name');
    });

    test('toJson fromJson round-trip', () {
      final rule = ExploreRule(bookList: '.list', name: '.name');
      final json = rule.toJson();
      final restored = ExploreRule.fromJson(json);
      expect(restored.bookList, rule.bookList);
      expect(restored.name, rule.name);
    });
  });

  group('ExploreKind', () {
    test('default constructor has empty title', () {
      const kind = ExploreKind();
      expect(kind.title, '');
      expect(kind.url, isNull);
      expect(kind.style, isNull);
    });

    test('custom constructor values', () {
      const style = FlexChildStyle(layoutFlexGrow: 1.0);
      const kind = ExploreKind(title: '玄幻', url: 'xuanhuan', style: style);
      expect(kind.title, '玄幻');
      expect(kind.url, 'xuanhuan');
      expect(kind.style, isNotNull);
      expect(kind.style!.layoutFlexGrow, 1.0);
    });

    test('getStyle returns default when style is null', () {
      const kind = ExploreKind(title: 'test');
      final style = kind.getStyle();
      expect(style.layoutFlexGrow, 0.0);
      expect(style.layoutFlexShrink, 1.0);
    });

    test('getStyle returns custom style when set', () {
      const customStyle = FlexChildStyle(layoutFlexGrow: 2.0);
      const kind = ExploreKind(title: 'test', style: customStyle);
      final style = kind.getStyle();
      expect(style.layoutFlexGrow, 2.0);
    });

    test('copyWith preserves values', () {
      const kind = ExploreKind(title: '玄幻', url: 'xh');
      final copied = kind.copyWith(title: '武侠');
      expect(copied.title, '武侠');
      expect(copied.url, 'xh');
    });

    test('toJson fromJson round-trip', () {
      const kind = ExploreKind(title: '玄幻', url: 'xuanhuan');
      final json = kind.toJson();
      final restored = ExploreKind.fromJson(json);
      expect(restored.title, kind.title);
      expect(restored.url, kind.url);
    });

    test('toString contains title and url', () {
      const kind = ExploreKind(title: 'test', url: 'url');
      expect(kind.toString(), contains('test'));
      expect(kind.toString(), contains('url'));
    });
  });

  group('FlexChildStyle', () {
    test('default constructor values', () {
      const style = FlexChildStyle();
      expect(style.layoutFlexGrow, 0.0);
      expect(style.layoutFlexShrink, 1.0);
      expect(style.layoutAlignSelf, 'auto');
      expect(style.layoutFlexBasisPercent, -1.0);
      expect(style.layoutWrapBefore, false);
    });

    test('custom constructor values', () {
      const style = FlexChildStyle(
        layoutFlexGrow: 2.0,
        layoutFlexShrink: 0.5,
        layoutAlignSelf: 'center',
        layoutFlexBasisPercent: 0.5,
        layoutWrapBefore: true,
      );
      expect(style.layoutFlexGrow, 2.0);
      expect(style.layoutFlexShrink, 0.5);
      expect(style.layoutAlignSelf, 'center');
      expect(style.layoutFlexBasisPercent, 0.5);
      expect(style.layoutWrapBefore, true);
    });

    test('defaultStyle is default values', () {
      const style = FlexChildStyle.defaultStyle;
      expect(style.layoutFlexGrow, 0.0);
      expect(style.layoutFlexShrink, 1.0);
      expect(style.layoutAlignSelf, 'auto');
    });

    test('getAlignSelf maps correctly', () {
      expect(const FlexChildStyle(layoutAlignSelf: 'auto').getAlignSelf(), -1);
      expect(const FlexChildStyle(layoutAlignSelf: 'flex_start').getAlignSelf(), 0);
      expect(const FlexChildStyle(layoutAlignSelf: 'flex_end').getAlignSelf(), 1);
      expect(const FlexChildStyle(layoutAlignSelf: 'center').getAlignSelf(), 2);
      expect(const FlexChildStyle(layoutAlignSelf: 'baseline').getAlignSelf(), 3);
      expect(const FlexChildStyle(layoutAlignSelf: 'stretch').getAlignSelf(), 4);
    });

    test('getAlignSelf returns -1 for unknown value', () {
      expect(const FlexChildStyle(layoutAlignSelf: 'unknown').getAlignSelf(), -1);
    });

    test('copyWith preserves values', () {
      const style = FlexChildStyle(layoutFlexGrow: 1.0);
      final copied = style.copyWith(layoutFlexShrink: 0.0);
      expect(copied.layoutFlexGrow, 1.0);
      expect(copied.layoutFlexShrink, 0.0);
    });

    test('fromJson converts with mixed snake_case/camelCase keys', () {
      // The .g.dart expects keys like 'layout_flexGrow' (mixed format from @JsonKey)
      // After fix: FlexChildStyle.fromJson no longer applies camelToSnakeKeys,
      // so keys are used as-is and match @JsonKey names correctly
      final json = {
        'layout_flexGrow': 2.0,
        'layout_flexShrink': 0.5,
        'layout_alignSelf': 'center',
        'layout_flexBasisPercent': 0.3,
        'layout_wrapBefore': true,
      };
      final style = FlexChildStyle.fromJson(json);
      expect(style.layoutFlexGrow, 2.0);
      expect(style.layoutFlexShrink, 0.5);
      expect(style.layoutAlignSelf, 'center');
    });

    test('toJson fromJson round-trip preserves custom values', () {
      const style = FlexChildStyle(
        layoutFlexGrow: 1.5,
        layoutAlignSelf: 'flex_start',
      );
      final json = style.toJson();
      final restored = FlexChildStyle.fromJson(json);
      expect(restored.layoutFlexGrow, 1.5);
      expect(restored.layoutAlignSelf, 'flex_start');
    });
  });

  group('BookInfoRule', () {
    test('default constructor has null fields', () {
      final rule = BookInfoRule();
      expect(rule.init, isNull);
      expect(rule.name, isNull);
      expect(rule.author, isNull);
      expect(rule.intro, isNull);
      expect(rule.kind, isNull);
      expect(rule.lastChapter, isNull);
      expect(rule.updateTime, isNull);
      expect(rule.coverUrl, isNull);
      expect(rule.tocUrl, isNull);
      expect(rule.wordCount, isNull);
      expect(rule.canReName, isNull);
      expect(rule.downloadUrls, isNull);
    });

    test('custom constructor values', () {
      final rule = BookInfoRule(
        init: 'document',
        name: '.book-name',
        author: '.author',
        intro: '.intro',
        kind: '.kind',
        lastChapter: '.last',
        updateTime: '.time',
        coverUrl: '.cover@src',
        tocUrl: '.toc@href',
        wordCount: '.count',
        canReName: 'true',
        downloadUrls: '.download',
      );
      expect(rule.init, 'document');
      expect(rule.name, '.book-name');
      expect(rule.author, '.author');
      expect(rule.canReName, 'true');
      expect(rule.downloadUrls, '.download');
    });

    test('copyWith preserves values', () {
      final rule = BookInfoRule(name: '.name', author: '.author');
      final copied = rule.copyWith(name: '.new-name');
      expect(copied.author, '.author');
      expect(copied.name, '.new-name');
    });

    test('toJson fromJson round-trip', () {
      final rule = BookInfoRule(
        name: '.name',
        coverUrl: '.cover',
        tocUrl: '.toc',
        canReName: '1',
      );
      final json = rule.toJson();
      final restored = BookInfoRule.fromJson(json);
      expect(restored.name, rule.name);
      expect(restored.coverUrl, rule.coverUrl);
      expect(restored.tocUrl, rule.tocUrl);
      expect(restored.canReName, rule.canReName);
    });

    test('toJson uses correct JSON keys', () {
      final rule = BookInfoRule(
        lastChapter: '.lc',
        updateTime: '.ut',
        coverUrl: '.cu',
        tocUrl: '.tu',
        wordCount: '.wc',
        canReName: '1',
        downloadUrls: '.dl',
      );
      final json = rule.toJson();
      expect(json['lastChapter'], '.lc');
      expect(json['updateTime'], '.ut');
      expect(json['coverUrl'], '.cu');
      expect(json['tocUrl'], '.tu');
      expect(json['wordCount'], '.wc');
      expect(json['canReName'], '1');
      expect(json['downloadUrls'], '.dl');
    });
  });

  group('TocRule', () {
    test('default constructor has null fields', () {
      const rule = TocRule();
      expect(rule.preUpdateJs, isNull);
      expect(rule.chapterList, isNull);
      expect(rule.chapterName, isNull);
      expect(rule.chapterUrl, isNull);
      expect(rule.formatJs, isNull);
      expect(rule.isVolume, isNull);
      expect(rule.isVip, isNull);
      expect(rule.isPay, isNull);
      expect(rule.updateTime, isNull);
      expect(rule.nextTocUrl, isNull);
    });

    test('custom constructor values', () {
      const rule = TocRule(
        preUpdateJs: 'js code',
        chapterList: '.chapter-list',
        chapterName: '.name',
        chapterUrl: '.url@href',
        formatJs: 'format',
        isVolume: '@css',
        isVip: '@js',
        isPay: '@pay',
        updateTime: '.time',
        nextTocUrl: '.next@href',
      );
      expect(rule.preUpdateJs, 'js code');
      expect(rule.chapterList, '.chapter-list');
      expect(rule.chapterName, '.name');
      expect(rule.chapterUrl, '.url@href');
      expect(rule.nextTocUrl, '.next@href');
    });

    test('copyWith preserves values', () {
      const rule = TocRule(chapterList: '.list', chapterName: '.name');
      final copied = rule.copyWith(chapterName: '.new-name');
      expect(copied.chapterList, '.list');
      expect(copied.chapterName, '.new-name');
    });

    test('toJson fromJson round-trip', () {
      const rule = TocRule(
        chapterList: '.list',
        chapterName: '.name',
        nextTocUrl: '.next',
      );
      final json = rule.toJson();
      final restored = TocRule.fromJson(json);
      expect(restored.chapterList, rule.chapterList);
      expect(restored.chapterName, rule.chapterName);
      expect(restored.nextTocUrl, rule.nextTocUrl);
    });

    test('toJson uses correct JSON keys', () {
      const rule = TocRule(
        preUpdateJs: 'js',
        chapterList: '.cl',
        chapterName: '.cn',
        chapterUrl: '.cu',
        formatJs: 'fj',
        isVolume: 'iv',
        isVip: 'ivip',
        isPay: 'ip',
        updateTime: '.ut',
        nextTocUrl: '.ntu',
      );
      final json = rule.toJson();
      expect(json['preUpdateJs'], 'js');
      expect(json['chapterList'], '.cl');
      expect(json['chapterName'], '.cn');
      expect(json['chapterUrl'], '.cu');
      expect(json['formatJs'], 'fj');
      expect(json['isVolume'], 'iv');
      expect(json['isVip'], 'ivip');
      expect(json['isPay'], 'ip');
      expect(json['updateTime'], '.ut');
      expect(json['nextTocUrl'], '.ntu');
    });
  });

  group('ContentRule', () {
    test('default constructor has null fields', () {
      final rule = ContentRule();
      expect(rule.content, isNull);
      expect(rule.title, isNull);
      expect(rule.nextContentUrl, isNull);
      expect(rule.webJs, isNull);
      expect(rule.sourceRegex, isNull);
      expect(rule.replaceRegex, isNull);
      expect(rule.imageStyle, isNull);
      expect(rule.imageDecode, isNull);
      expect(rule.payAction, isNull);
    });

    test('custom constructor values', () {
      final rule = ContentRule(
        content: '#content',
        title: '.title',
        nextContentUrl: '.next@href',
        webJs: 'window.content',
        sourceRegex: 'source\\d+',
        replaceRegex: '\\s+',
        imageStyle: 'FULL',
        imageDecode: 'decode(bytes)',
        payAction: 'pay()',
      );
      expect(rule.content, '#content');
      expect(rule.title, '.title');
      expect(rule.nextContentUrl, '.next@href');
      expect(rule.webJs, 'window.content');
      expect(rule.sourceRegex, 'source\\d+');
      expect(rule.replaceRegex, '\\s+');
      expect(rule.imageStyle, 'FULL');
      expect(rule.imageDecode, 'decode(bytes)');
      expect(rule.payAction, 'pay()');
    });

    test('copyWith preserves values', () {
      final rule = ContentRule(content: '#content', title: '.title');
      final copied = rule.copyWith(content: '#new-content');
      expect(copied.title, '.title');
      expect(copied.content, '#new-content');
    });

    test('toJson fromJson round-trip', () {
      final rule = ContentRule(
        content: '#content',
        nextContentUrl: '.next',
        replaceRegex: '\\n',
      );
      final json = rule.toJson();
      final restored = ContentRule.fromJson(json);
      expect(restored.content, rule.content);
      expect(restored.nextContentUrl, rule.nextContentUrl);
      expect(restored.replaceRegex, rule.replaceRegex);
    });

    test('toJson uses correct JSON keys', () {
      final rule = ContentRule(
        nextContentUrl: '.ncu',
        webJs: 'wj',
        sourceRegex: 'sr',
        replaceRegex: 'rr',
        imageStyle: 'is',
        imageDecode: 'id',
        payAction: 'pa',
      );
      final json = rule.toJson();
      expect(json['nextContentUrl'], '.ncu');
      expect(json['webJs'], 'wj');
      expect(json['sourceRegex'], 'sr');
      expect(json['replaceRegex'], 'rr');
      expect(json['imageStyle'], 'is');
      expect(json['imageDecode'], 'id');
      expect(json['payAction'], 'pa');
    });
  });

  group('ReviewRule', () {
    test('default constructor has null fields', () {
      final rule = ReviewRule();
      expect(rule.reviewUrl, isNull);
      expect(rule.avatarRule, isNull);
      expect(rule.contentRule, isNull);
      expect(rule.postTimeRule, isNull);
      expect(rule.reviewQuoteUrl, isNull);
      expect(rule.voteUpUrl, isNull);
      expect(rule.voteDownUrl, isNull);
      expect(rule.postReviewUrl, isNull);
      expect(rule.postQuoteUrl, isNull);
      expect(rule.deleteUrl, isNull);
    });

    test('custom constructor values', () {
      final rule = ReviewRule(
        reviewUrl: 'https://example.com/review',
        avatarRule: '.avatar@src',
        contentRule: '.content',
        postTimeRule: '.time',
        reviewQuoteUrl: '.quote@href',
        voteUpUrl: 'voteUp()',
        voteDownUrl: 'voteDown()',
        postReviewUrl: 'post()',
        postQuoteUrl: 'quote()',
        deleteUrl: 'delete()',
      );
      expect(rule.reviewUrl, 'https://example.com/review');
      expect(rule.avatarRule, '.avatar@src');
      expect(rule.contentRule, '.content');
      expect(rule.postTimeRule, '.time');
    });

    test('copyWith preserves values', () {
      final rule = ReviewRule(reviewUrl: 'url', contentRule: '.content');
      final copied = rule.copyWith(contentRule: '.new-content');
      expect(copied.reviewUrl, 'url');
      expect(copied.contentRule, '.new-content');
    });

    test('toJson fromJson round-trip', () {
      final rule = ReviewRule(
        reviewUrl: 'url',
        contentRule: '.content',
        voteUpUrl: 'voteUp',
      );
      final json = rule.toJson();
      final restored = ReviewRule.fromJson(json);
      expect(restored.reviewUrl, rule.reviewUrl);
      expect(restored.contentRule, rule.contentRule);
      expect(restored.voteUpUrl, rule.voteUpUrl);
    });

    test('toJson uses correct JSON keys', () {
      final rule = ReviewRule(
        reviewUrl: 'ru',
        avatarRule: 'ar',
        contentRule: 'cr',
        postTimeRule: 'ptr',
        reviewQuoteUrl: 'rqu',
        voteUpUrl: 'vuu',
        voteDownUrl: 'vdu',
        postReviewUrl: 'pru',
        postQuoteUrl: 'pqu',
        deleteUrl: 'du',
      );
      final json = rule.toJson();
      expect(json['reviewUrl'], 'ru');
      expect(json['avatarRule'], 'ar');
      expect(json['contentRule'], 'cr');
      expect(json['postTimeRule'], 'ptr');
      expect(json['reviewQuoteUrl'], 'rqu');
      expect(json['voteUpUrl'], 'vuu');
      expect(json['voteDownUrl'], 'vdu');
      expect(json['postReviewUrl'], 'pru');
      expect(json['postQuoteUrl'], 'pqu');
      expect(json['deleteUrl'], 'du');
    });
  });

  group('RowUi', () {
    test('default constructor values', () {
      const ui = RowUi();
      expect(ui.name, '');
      expect(ui.type, 'text');
      expect(ui.action, isNull);
      expect(ui.style, isNull);
    });

    test('custom constructor values', () {
      const style = FlexChildStyle(layoutFlexGrow: 1.0);
      const ui = RowUi(name: 'username', type: 'password', action: 'login', style: style);
      expect(ui.name, 'username');
      expect(ui.type, 'password');
      expect(ui.action, 'login');
      expect(ui.style, isNotNull);
    });

    test('getStyle returns default when style is null', () {
      const ui = RowUi();
      final style = ui.getStyle();
      expect(style.layoutFlexGrow, 0.0);
    });

    test('getStyle returns custom style when set', () {
      const customStyle = FlexChildStyle(layoutFlexGrow: 3.0);
      const ui = RowUi(style: customStyle);
      final style = ui.getStyle();
      expect(style.layoutFlexGrow, 3.0);
    });

    test('copyWith preserves values', () {
      const ui = RowUi(name: 'test', type: 'button');
      final copied = ui.copyWith(name: 'new-name');
      expect(copied.type, 'button');
      expect(copied.name, 'new-name');
    });

    test('toJson fromJson round-trip', () {
      const ui = RowUi(name: 'field', type: 'text', action: 'submit');
      final json = ui.toJson();
      final restored = RowUi.fromJson(json);
      expect(restored.name, ui.name);
      expect(restored.type, ui.type);
      expect(restored.action, ui.action);
    });

    test('RowUiType constants', () {
      expect(RowUiType.text, 'text');
      expect(RowUiType.password, 'password');
      expect(RowUiType.button, 'button');
    });
  });
}
