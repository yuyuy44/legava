import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/storage/backup_config.dart';
import '../i18n_test_helper.dart';

void main() {
  setUpAll(initTestI18n);

  setUp(() {
    BackupConfig.ignoreConfig.clear();
  });

  group('ignoreKeys', () {
    test('contains all expected keys', () {
      expect(BackupConfig.ignoreKeys, [
        'readConfig',
        'themeMode',
        'themeConfig',
        'coverConfig',
        'bookshelfLayout',
        'showRss',
        'threadCount',
        'localBook',
      ]);
    });

    test('has 8 elements', () {
      expect(BackupConfig.ignoreKeys.length, 8);
    });

    test('contains readConfigKey constant', () {
      expect(BackupConfig.ignoreKeys, contains(BackupConfig.readConfigKey));
    });

    test('contains themeConfigKey constant', () {
      expect(BackupConfig.ignoreKeys, contains(BackupConfig.themeConfigKey));
    });

    test('contains coverConfigKey constant', () {
      expect(BackupConfig.ignoreKeys, contains(BackupConfig.coverConfigKey));
    });

    test('contains localBookKey constant', () {
      expect(BackupConfig.ignoreKeys, contains(BackupConfig.localBookKey));
    });
  });

  group('ignoreTitle', () {
    test('has same length as ignoreKeys', () {
      expect(BackupConfig.ignoreTitle.length, BackupConfig.ignoreKeys.length);
    });

    // 注意：这些标题取自 i18n 资源（assets/i18n/*.json），
    // 译文调整时需要同步更新本断言，否则会出现「翻译改了测试就挂」的情况。
    test('contains expected Chinese titles', () {
      expect(BackupConfig.ignoreTitle, [
        '阅读界面设置',
        '主题模式',
        '主题配置',
        '封面设置',
        '书架布局',
        '显示订阅',
        '线程数',
        '本地书籍',
      ]);
    });
  });

  group('ignorePrefKeys', () {
    test('contains expected keys', () {
      expect(BackupConfig.ignorePrefKeys, [
        'defaultCover',
        'defaultCoverDark',
        'backupUri', // PreferKey.backupPath 实际值为 'backupUri'（与原项目一致）
        'defaultBookTreeUri',
        'webDavDeviceName',
        'launcherIcon',
        'bitmapCacheSize',
        'webServiceWakeLock',
        'readAloudWakeLock',
        'audioPlayWakeLock',
      ]);
    });

    test('has 10 elements', () {
      expect(BackupConfig.ignorePrefKeys.length, 10);
    });
  });

  group('readPrefKeys', () {
    test('contains expected keys', () {
      expect(BackupConfig.readPrefKeys, [
        'readStyleSelect',
        'comicStyleSelect',
        'shareLayout',
        'hideStatusBar',
        'hideNavigationBar',
        'autoReadSpeed',
        'clickActionTopLeft',
        'clickActionTopCenter',
        'clickActionTopRight',
        'clickActionMiddleLeft',
        'clickActionMiddleCenter',
        'clickActionMiddleRight',
        'clickActionBottomLeft',
        'clickActionBottomCenter',
        'clickActionBottomRight',
      ]);
    });

    test('has 15 elements', () {
      expect(BackupConfig.readPrefKeys.length, 15);
    });
  });

  group('themePrefKeys', () {
    test('contains expected keys', () {
      expect(BackupConfig.themePrefKeys, [
        'colorPrimary',
        'colorAccent',
        'colorBackground',
        'colorBottomBackground',
        'backgroundImage',
        'backgroundImageBlurring',
        'colorPrimaryNight',
        'colorAccentNight',
        'colorBackgroundNight',
        'colorBottomBackgroundNight',
        'backgroundImageNight',
        'backgroundImageNightBlurring',
      ]);
    });

    test('has 12 elements', () {
      expect(BackupConfig.themePrefKeys.length, 12);
    });
  });

  group('coverPrefKeys', () {
    test('contains expected keys', () {
      expect(BackupConfig.coverPrefKeys, [
        'useDefaultCover',
        'loadCoverOnlyWifi',
        'coverShowName',
        'coverShowAuthor',
        'coverShowNameN',
        'coverShowAuthorN',
        'coverFont',
      ]);
    });

    test('has 7 elements', () {
      expect(BackupConfig.coverPrefKeys.length, 7);
    });
  });

  group('keyIsNotIgnore - default behavior', () {
    test('returns true for unknown key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('unknownKey'), true);
    });

    test('returns true for readConfig key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('readConfig'), true);
    });

    test('returns true for themeMode key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('themeMode'), true);
    });

    test('returns true for themeConfig key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('themeConfig'), true);
    });

    test('returns true for coverConfig key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('coverConfig'), true);
    });

    test('returns true for bookshelfLayout key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('bookshelfLayout'), true);
    });

    test('returns true for showRss key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('showRss'), true);
    });

    test('returns true for threadCount key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('threadCount'), true);
    });

    test('returns true for localBook key when no ignore config set', () {
      expect(BackupConfig.keyIsNotIgnore('localBook'), true);
    });
  });

  group('keyIsNotIgnore - ignorePrefKeys always ignored', () {
    test('returns false for defaultCover', () {
      expect(BackupConfig.keyIsNotIgnore('defaultCover'), false);
    });

    test('returns false for defaultCoverDark', () {
      expect(BackupConfig.keyIsNotIgnore('defaultCoverDark'), false);
    });

    test('returns false for backupPath (PreferKey.backupPath = backupUri)', () {
      expect(BackupConfig.keyIsNotIgnore('backupUri'), false);
    });

    test('returns false for defaultBookTreeUri', () {
      expect(BackupConfig.keyIsNotIgnore('defaultBookTreeUri'), false);
    });

    test('returns false for webDavDeviceName', () {
      expect(BackupConfig.keyIsNotIgnore('webDavDeviceName'), false);
    });

    test('returns false for launcherIcon', () {
      expect(BackupConfig.keyIsNotIgnore('launcherIcon'), false);
    });

    test('returns false for bitmapCacheSize', () {
      expect(BackupConfig.keyIsNotIgnore('bitmapCacheSize'), false);
    });

    test('returns false for webServiceWakeLock', () {
      expect(BackupConfig.keyIsNotIgnore('webServiceWakeLock'), false);
    });

    test('returns false for readAloudWakeLock', () {
      expect(BackupConfig.keyIsNotIgnore('readAloudWakeLock'), false);
    });

    test('returns false for audioPlayWakeLock', () {
      expect(BackupConfig.keyIsNotIgnore('audioPlayWakeLock'), false);
    });
  });

  group('keyIsNotIgnore - ignoreReadConfig', () {
    test('returns true for readPrefKey when ignoreReadConfig is false', () {
      expect(BackupConfig.keyIsNotIgnore('readStyleSelect'), true);
    });

    test('returns false for readPrefKey when ignoreReadConfig is true', () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('readStyleSelect'), false);
    });

    test('returns false for all readPrefKeys when ignoreReadConfig is true',
        () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      for (final key in BackupConfig.readPrefKeys) {
        expect(BackupConfig.keyIsNotIgnore(key), false);
      }
    });

    test('returns true for non-read key when ignoreReadConfig is true', () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('someOtherKey'), true);
    });
  });

  group('keyIsNotIgnore - ignoreThemeConfig', () {
    test('returns true for themePrefKey when ignoreThemeConfig is false', () {
      expect(BackupConfig.keyIsNotIgnore('colorPrimary'), true);
    });

    test('returns false for themePrefKey when ignoreThemeConfig is true', () {
      BackupConfig.ignoreConfig['themeConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('colorPrimary'), false);
    });

    test('returns false for all themePrefKeys when ignoreThemeConfig is true',
        () {
      BackupConfig.ignoreConfig['themeConfig'] = true;
      for (final key in BackupConfig.themePrefKeys) {
        expect(BackupConfig.keyIsNotIgnore(key), false);
      }
    });
  });

  group('keyIsNotIgnore - ignoreCoverConfig', () {
    test('returns true for coverPrefKey when ignoreCoverConfig is false', () {
      expect(BackupConfig.keyIsNotIgnore('useDefaultCover'), true);
    });

    test('returns false for coverPrefKey when ignoreCoverConfig is true', () {
      BackupConfig.ignoreConfig['coverConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('useDefaultCover'), false);
    });

    test('returns false for all coverPrefKeys when ignoreCoverConfig is true',
        () {
      BackupConfig.ignoreConfig['coverConfig'] = true;
      for (final key in BackupConfig.coverPrefKeys) {
        expect(BackupConfig.keyIsNotIgnore(key), false);
      }
    });
  });

  group('keyIsNotIgnore - ignoreThemeMode', () {
    test('returns true for themeMode when ignoreThemeMode is false', () {
      expect(BackupConfig.keyIsNotIgnore('themeMode'), true);
    });

    test('returns false for themeMode when ignoreThemeMode is true', () {
      BackupConfig.ignoreConfig['themeMode'] = true;
      expect(BackupConfig.keyIsNotIgnore('themeMode'), false);
    });

    test('returns true for other keys when ignoreThemeMode is true', () {
      BackupConfig.ignoreConfig['themeMode'] = true;
      expect(BackupConfig.keyIsNotIgnore('otherKey'), true);
    });
  });

  group('keyIsNotIgnore - ignoreBookshelfLayout', () {
    test('returns true for bookshelfLayout when ignoreBookshelfLayout is false',
        () {
      expect(BackupConfig.keyIsNotIgnore('bookshelfLayout'), true);
    });

    test('returns false for bookshelfLayout when ignoreBookshelfLayout is true',
        () {
      BackupConfig.ignoreConfig['bookshelfLayout'] = true;
      expect(BackupConfig.keyIsNotIgnore('bookshelfLayout'), false);
    });
  });

  group('keyIsNotIgnore - ignoreShowRss', () {
    test('returns true for showRss when ignoreShowRss is false', () {
      expect(BackupConfig.keyIsNotIgnore('showRss'), true);
    });

    test('returns false for showRss when ignoreShowRss is true', () {
      BackupConfig.ignoreConfig['showRss'] = true;
      expect(BackupConfig.keyIsNotIgnore('showRss'), false);
    });
  });

  group('keyIsNotIgnore - ignoreThreadCount', () {
    test('returns true for threadCount when ignoreThreadCount is false', () {
      expect(BackupConfig.keyIsNotIgnore('threadCount'), true);
    });

    test('returns false for threadCount when ignoreThreadCount is true', () {
      BackupConfig.ignoreConfig['threadCount'] = true;
      expect(BackupConfig.keyIsNotIgnore('threadCount'), false);
    });
  });

  group('Getters - default values', () {
    test('ignoreReadConfig returns false by default', () {
      expect(BackupConfig.ignoreReadConfig, false);
    });

    test('ignoreThemeMode returns false by default', () {
      expect(BackupConfig.ignoreThemeMode, false);
    });

    test('ignoreThemeConfig returns false by default', () {
      expect(BackupConfig.ignoreThemeConfig, false);
    });

    test('ignoreCoverConfig returns false by default', () {
      expect(BackupConfig.ignoreCoverConfig, false);
    });

    test('ignoreBookshelfLayout returns false by default', () {
      expect(BackupConfig.ignoreBookshelfLayout, false);
    });

    test('ignoreShowRss returns false by default', () {
      expect(BackupConfig.ignoreShowRss, false);
    });

    test('ignoreThreadCount returns false by default', () {
      expect(BackupConfig.ignoreThreadCount, false);
    });

    test('ignoreLocalBook returns false by default', () {
      expect(BackupConfig.ignoreLocalBook, false);
    });
  });

  group('Getters - when set to true', () {
    test('ignoreReadConfig returns true when set', () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      expect(BackupConfig.ignoreReadConfig, true);
    });

    test('ignoreThemeMode returns true when set', () {
      BackupConfig.ignoreConfig['themeMode'] = true;
      expect(BackupConfig.ignoreThemeMode, true);
    });

    test('ignoreThemeConfig returns true when set', () {
      BackupConfig.ignoreConfig['themeConfig'] = true;
      expect(BackupConfig.ignoreThemeConfig, true);
    });

    test('ignoreCoverConfig returns true when set', () {
      BackupConfig.ignoreConfig['coverConfig'] = true;
      expect(BackupConfig.ignoreCoverConfig, true);
    });

    test('ignoreBookshelfLayout returns true when set', () {
      BackupConfig.ignoreConfig['bookshelfLayout'] = true;
      expect(BackupConfig.ignoreBookshelfLayout, true);
    });

    test('ignoreShowRss returns true when set', () {
      BackupConfig.ignoreConfig['showRss'] = true;
      expect(BackupConfig.ignoreShowRss, true);
    });

    test('ignoreThreadCount returns true when set', () {
      BackupConfig.ignoreConfig['threadCount'] = true;
      expect(BackupConfig.ignoreThreadCount, true);
    });

    test('ignoreLocalBook returns true when set', () {
      BackupConfig.ignoreConfig['localBook'] = true;
      expect(BackupConfig.ignoreLocalBook, true);
    });
  });

  group('Getters - when set to false explicitly', () {
    test('ignoreReadConfig returns false when set to false', () {
      BackupConfig.ignoreConfig['readConfig'] = false;
      expect(BackupConfig.ignoreReadConfig, false);
    });

    test('ignoreThemeMode returns false when set to false', () {
      BackupConfig.ignoreConfig['themeMode'] = false;
      expect(BackupConfig.ignoreThemeMode, false);
    });

    test('ignoreLocalBook returns false when set to false', () {
      BackupConfig.ignoreConfig['localBook'] = false;
      expect(BackupConfig.ignoreLocalBook, false);
    });
  });

  group('keyIsNotIgnore - multiple ignore configs', () {
    test('returns false for readPrefKey and themePrefKey when both ignored', () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      BackupConfig.ignoreConfig['themeConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('readStyleSelect'), false);
      expect(BackupConfig.keyIsNotIgnore('colorPrimary'), false);
    });

    test('returns true for non-ignored key when some configs are ignored', () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      BackupConfig.ignoreConfig['themeConfig'] = true;
      expect(BackupConfig.keyIsNotIgnore('someRandomKey'), true);
    });

    test('returns false for all ignored key types when all configs are set',
        () {
      BackupConfig.ignoreConfig['readConfig'] = true;
      BackupConfig.ignoreConfig['themeConfig'] = true;
      BackupConfig.ignoreConfig['coverConfig'] = true;
      BackupConfig.ignoreConfig['themeMode'] = true;
      BackupConfig.ignoreConfig['bookshelfLayout'] = true;
      BackupConfig.ignoreConfig['showRss'] = true;
      BackupConfig.ignoreConfig['threadCount'] = true;

      expect(BackupConfig.keyIsNotIgnore('readStyleSelect'), false);
      expect(BackupConfig.keyIsNotIgnore('colorPrimary'), false);
      expect(BackupConfig.keyIsNotIgnore('useDefaultCover'), false);
      expect(BackupConfig.keyIsNotIgnore('themeMode'), false);
      expect(BackupConfig.keyIsNotIgnore('bookshelfLayout'), false);
      expect(BackupConfig.keyIsNotIgnore('showRss'), false);
      expect(BackupConfig.keyIsNotIgnore('threadCount'), false);
    });
  });
}
