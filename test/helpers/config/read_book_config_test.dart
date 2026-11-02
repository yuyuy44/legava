import 'package:flutter/painting.dart' show FontWeight;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

/// 对应上游 ReadBookConfig（titleFont/titleBold/titleLineSpacingExtra）与
/// ChapterProvider.getPaints 的口径。
///
/// 覆盖：
/// - Config 三个新字段的 JSON 往返（含老配置缺字段时的默认值）；
/// - 标题字重映射（titleBold: -1 跟随 / 0 / 1 / 2）；
/// - ReadBookConfig 访问器的越界收敛。
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    // initConfigs 会填充 configList（读不到配置文件时回落 assets 默认配置），
    // durConfig setter 需要非空列表。
    await ReadBookConfig.initConfigs();
  });

  group('Config 标题排版字段', () {
    test('默认值：标题跟随正文、行距偏移 0', () {
      final c = Config();
      expect(c.titleFont, '');
      expect(c.titleBold, -1);
      expect(c.titleLineSpacingExtra, 0);
    });

    test('JSON 往返保留三个新字段', () {
      final c = Config(
        titleFont: '/tmp/font/Title.ttf',
        titleBold: 2,
        titleLineSpacingExtra: 15,
      );
      final restored = Config.fromJson(c.toJson());
      expect(restored.titleFont, '/tmp/font/Title.ttf');
      expect(restored.titleBold, 2);
      expect(restored.titleLineSpacingExtra, 15);
    });

    test('老配置（无新字段）回落到默认值', () {
      final c = Config.fromJson(const {'name': 'old', 'textBold': 1});
      expect(c.titleFont, '');
      expect(c.titleBold, -1);
      expect(c.titleLineSpacingExtra, 0);
    });

    test('copyWith 可单独覆盖标题字段', () {
      final c = Config(titleBold: 0).copyWith(titleBold: 1);
      expect(c.titleBold, 1);
      expect(c.textBold, 0);
    });
  });

  group('标题字重映射（对应原项目 getPaints titleFont 分支）', () {
    test('titleBold = 0/1/2 覆盖正文派生', () {
      expect(ChapterProvider.titleFontWeightOf(0, 1), FontWeight.normal);
      expect(ChapterProvider.titleFontWeightOf(1, 1), FontWeight.bold);
      expect(ChapterProvider.titleFontWeightOf(2, 1), FontWeight.w300);
    });

    test('titleBold = -1 时按 legacy 规则随 textBold 派生', () {
      expect(ChapterProvider.titleFontWeightOf(-1, 1), FontWeight.w900);
      expect(ChapterProvider.titleFontWeightOf(-1, 2), FontWeight.normal);
      expect(ChapterProvider.titleFontWeightOf(-1, 0), FontWeight.bold);
    });

    test('正文字重映射不变', () {
      expect(ChapterProvider.textFontWeightOf(0), FontWeight.normal);
      expect(ChapterProvider.textFontWeightOf(1), FontWeight.bold);
      expect(ChapterProvider.textFontWeightOf(2), FontWeight.w300);
    });
  });

  group('ReadBookConfig 标题排版访问器', () {
    test('titleBold 访问器越界收敛到 -1', () {
      // Config 本身不做 clamp（对齐原项目 Config 裸字段），
      // clamp 发生在 ReadBookConfig 访问器：读非法值回落 -1。
      ReadBookConfig.durConfig = Config(titleBold: 99);
      expect(ReadBookConfig().titleBold, -1);
      ReadBookConfig.durConfig = Config(titleBold: 1);
      expect(ReadBookConfig().titleBold, 1);
    });

    test('titleLineSpacingExtra 收敛到 -20..30', () {
      ReadBookConfig.durConfig = Config(titleLineSpacingExtra: 99);
      expect(ReadBookConfig().titleLineSpacingExtra, 30);
      ReadBookConfig.durConfig = Config(titleLineSpacingExtra: -99);
      expect(ReadBookConfig().titleLineSpacingExtra, -20);
    });

    test('resolvedTitleFont 为空时回落到 textFont', () {
      ReadBookConfig.durConfig = Config(textFont: '/f/a.ttf', titleFont: '');
      expect(ReadBookConfig().resolvedTitleFont, '/f/a.ttf');
      ReadBookConfig.durConfig = Config(
        textFont: '/f/a.ttf',
        titleFont: '/f/b.ttf',
      );
      expect(ReadBookConfig().resolvedTitleFont, '/f/b.ttf');
    });
  });

  group('正文下划线线型字段（对应上游 01/13 线型增强）', () {
    test('默认：关闭且为实线', () {
      final c = Config();
      expect(c.underline, false);
      expect(c.underlineDashed, false);
    });

    test('JSON 往返保留 underline/underlineDashed', () {
      final c = Config(underline: true, underlineDashed: true);
      final restored = Config.fromJson(c.toJson());
      expect(restored.underline, true);
      expect(restored.underlineDashed, true);
    });

    test('老配置（无 underlineDashed 字段）回落实线', () {
      final c = Config.fromJson(const {'name': 'old', 'underline': true});
      expect(c.underline, true);
      expect(c.underlineDashed, false);
    });

    test('copyWith 可单独覆盖 underlineDashed', () {
      final c = Config(underline: true).copyWith(underlineDashed: true);
      expect(c.underline, true);
      expect(c.underlineDashed, true);
    });

    test('访问器代理到当前配置', () {
      ReadBookConfig.durConfig = Config(underline: true, underlineDashed: true);
      expect(ReadBookConfig().underline, true);
      expect(ReadBookConfig().underlineDashed, true);
    });
  });

  group('旧下划线配置迁移（underline/underlineDashed → underlineMode）', () {
    test('仅下划线 → 实线(1)', () {
      final c = Config(underline: true);
      c.migrateLegacyUnderline();
      expect(c.underlineMode, 1);
      expect(c.underlineConfigVersion, 1);
    });

    test('下划线+虚线 → 虚线(2)', () {
      final c = Config(underline: true, underlineDashed: true);
      c.migrateLegacyUnderline();
      expect(c.underlineMode, 2);
    });

    test('无下划线 → 保持关闭', () {
      final c = Config();
      c.migrateLegacyUnderline();
      expect(c.underlineMode, 0);
      expect(c.underlineConfigVersion, 1);
      expect(c.underline, isFalse);
    });

    test('已迁移过（version>=1）不再改写', () {
      final c = Config(underline: true, underlineConfigVersion: 1);
      c.migrateLegacyUnderline();
      // 用户后来手动改成波浪(5)，重跑迁移不能把它覆盖回实线
      expect(c.underlineMode, 0);
      expect(c.underlineConfigVersion, 1);
    });

    test('fromJson 自动触发迁移（模拟老配置 JSON）', () {
      final c = Config.fromJson({
        'name': 'legacy',
        'underline': true,
        'underlineDashed': true,
      });
      expect(c.underlineMode, 2);
      expect(c.underlineConfigVersion, 1);
    });

    test('新字段直接写入时不被迁移覆盖', () {
      final c = Config(underlineMode: 5); // 用户直接用新体系选了波浪线
      c.migrateLegacyUnderline();
      expect(c.underlineMode, 5);
      // 旧字段被同步为「有下划线」，读旧字段的代码看到一致状态
      expect(c.underline, isTrue);
      expect(c.underlineDashed, isFalse);
    });
  });

  group('配置对齐补齐字段的 JSON 往返（对应上游 Config）', () {
    test('标题颜色与编号样式', () {
      final c = Config(
        titleColor: 0xFF336699,
        titleNumberSize: 14,
        titleNumberColor: 0xFF888888,
        titleNumberSpacing: 6,
      );
      final back = Config.fromJson(c.toJson());
      expect(back.titleColor, 0xFF336699);
      expect(back.titleNumberSize, 14);
      expect(back.titleNumberColor, 0xFF888888);
      expect(back.titleNumberSpacing, 6);
    });

    test('页眉页脚自定义模板', () {
      final c = Config(
        tipHeaderLeftTemplate: '{time}',
        tipFooterRightTemplate: '{chapterTitle} {page}',
      );
      final back = Config.fromJson(c.toJson());
      expect(back.tipHeaderLeftTemplate, '{time}');
      expect(back.tipFooterRightTemplate, '{chapterTitle} {page}');
      // 未设置的模板保持 null
      expect(back.tipHeaderMiddleTemplate, isNull);
    });

    test('上下边距联动与缺省值', () {
      final c = Config(paddingTopBottomLinked: true);
      final back = Config.fromJson(c.toJson());
      expect(back.paddingTopBottomLinked, isTrue);
      // 缺字段时用默认值
      final empty = Config.fromJson({'name': 'x'});
      expect(empty.paddingTopBottomLinked, isFalse);
      expect(empty.titleColor, 0);
      expect(empty.titleNumberSize, 0);
      expect(empty.tipHeaderLeftTemplate, isNull);
    });
  });

  group('段评图标（对应上游 reviewIcon* 与 put/remove 模板管理）', () {
    test('JSON 往返保留 4 个字段', () {
      final c = Config(
        reviewIconColor: 0xFF66AA88,
        reviewIconSvg: '<svg>custom</svg>',
        reviewIconSvgTemplates: const [
          ReviewIconSvgTemplate(name: '赞', svg: '<svg>like</svg>'),
          ReviewIconSvgTemplate(name: '踩', svg: '<svg>dislike</svg>'),
        ],
        reviewIconScale: 150,
      );
      final back = Config.fromJson(c.toJson());
      expect(back.reviewIconColor, 0xFF66AA88);
      expect(back.reviewIconSvg, '<svg>custom</svg>');
      expect(back.reviewIconSvgTemplates.length, 2);
      expect(back.reviewIconSvgTemplates[0].name, '赞');
      expect(back.reviewIconSvgTemplates[0].svg, '<svg>like</svg>');
      expect(back.reviewIconScale, 150);
    });

    test('put 按 svg 去重：同 svg 只保留一条且可改名', () {
      ReadBookConfig().putReviewIconSvgTemplate('赞', '<svg>like</svg>');
      ReadBookConfig().putReviewIconSvgTemplate('点赞', '<svg>like</svg>');
      expect(ReadBookConfig().reviewIconSvgTemplates.length, 1);
      expect(ReadBookConfig().reviewIconSvgTemplates[0].name, '点赞');
      // 不同 svg 各占一条
      ReadBookConfig().putReviewIconSvgTemplate('踩', '<svg>dislike</svg>');
      expect(ReadBookConfig().reviewIconSvgTemplates.length, 2);
    });

    test('put 空名或空 svg 直接忽略', () {
      final before = ReadBookConfig().reviewIconSvgTemplates.length;
      ReadBookConfig().putReviewIconSvgTemplate('', '<svg>a</svg>');
      ReadBookConfig().putReviewIconSvgTemplate('名', '  ');
      expect(ReadBookConfig().reviewIconSvgTemplates.length, before);
    });

    test('remove 按 svg 删除', () {
      ReadBookConfig().putReviewIconSvgTemplate('赞', '<svg>like2</svg>');
      ReadBookConfig().putReviewIconSvgTemplate('踩', '<svg>dislike2</svg>');
      ReadBookConfig().removeReviewIconSvgTemplate('<svg>like2</svg>');
      expect(
        ReadBookConfig().reviewIconSvgTemplates.any(
          (t) => t.svg == '<svg>like2</svg>',
        ),
        isFalse,
      );
      ReadBookConfig().removeReviewIconSvgTemplate('<svg>dislike2</svg>');
    });

    test('reviewIconScale 收敛到 50..200（对齐上游 coerceIn）', () {
      ReadBookConfig().reviewIconScale = 10;
      expect(ReadBookConfig().reviewIconScale, 50);
      ReadBookConfig().reviewIconScale = 500;
      expect(ReadBookConfig().reviewIconScale, 200);
      ReadBookConfig().reviewIconScale = 120;
      expect(ReadBookConfig().reviewIconScale, 120);
      ReadBookConfig().reviewIconScale = 100; // 恢复默认
    });
  });
}
