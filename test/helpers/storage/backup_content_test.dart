import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/backup_config.dart';

/// 备份内容分组：每个开关必须能真实控制导出文件，且默认不改变原有备份行为。
///
/// 上游 contentKeys 有 12 项，其中封面/背景图片本端不打包，
/// 因此这里只保留 8 项能真实生效的分组（避免勾了没反应的空开关）。
void main() {
  setUp(() {
    BackupConfig.ignoreConfig.clear();
  });

  tearDown(() {
    BackupConfig.ignoreConfig.clear();
  });

  test('默认全部启用，升级后备份内容不变', () {
    for (final key in BackupConfig.contentKeys) {
      expect(BackupConfig.contentIsEnabled(key), isTrue, reason: key);
    }
  });

  test('显式置 false 才排除，置回 true 恢复', () {
    const key = BackupConfig.contentCookies;
    BackupConfig.ignoreConfig[key] = false;
    expect(BackupConfig.contentIsEnabled(key), isFalse);
    BackupConfig.ignoreConfig[key] = true;
    expect(BackupConfig.contentIsEnabled(key), isTrue);
  });

  test('各组互不干扰', () {
    BackupConfig.ignoreConfig[BackupConfig.contentCookies] = false;
    expect(BackupConfig.contentIsEnabled(BackupConfig.contentBookshelf), isTrue);
    expect(BackupConfig.contentIsEnabled(BackupConfig.contentSettings), isTrue);
  });

  test('文件名到内容键的映射覆盖主要导出文件', () {
    expect(BackupConfig.contentKeyOfFile('bookshelf.json'),
        BackupConfig.contentBookshelf);
    expect(BackupConfig.contentKeyOfFile('bookmark.json'),
        BackupConfig.contentAnnotations);
    expect(BackupConfig.contentKeyOfFile('bookSource.json'),
        BackupConfig.contentSources);
    expect(BackupConfig.contentKeyOfFile('replaceRule.json'),
        BackupConfig.contentRules);
    expect(BackupConfig.contentKeyOfFile('readRecord.json'),
        BackupConfig.contentHistory);
    expect(BackupConfig.contentKeyOfFile('cookies.json'),
        BackupConfig.contentCookies);
    expect(BackupConfig.contentKeyOfFile('runtimeSourceCache.json'),
        BackupConfig.contentSourceVariables);
    // 未列出的配置文件统一归「设置」，保证没有漏网文件绕过开关
    expect(BackupConfig.contentKeyOfFile('prefs.json'),
        BackupConfig.contentSettings);
  });

  test('每个内容键都有文案，且两组键不重叠', () {
    expect(BackupConfig.contentTitle.length, BackupConfig.contentKeys.length);
    for (final key in BackupConfig.contentKeys) {
      expect(BackupConfig.ignoreKeys.contains(key), isFalse,
          reason: '$key 与恢复忽略键冲突');
    }
  });
}
