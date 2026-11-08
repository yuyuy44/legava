import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/storage/backup_policy.dart';
import 'package:legava/services/mcp_policy.dart';
import 'package:legava/ui/widget/image/cover_load_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 回归：设置项必须真正作用于业务，不能只写配置没人读。
///
/// 覆盖：默认首页历史值不兼容、loadCoverOnlyWifi / autoBackupWebDav
/// 两个开关无消费方、我的页两个服务开关的启停条件。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('默认首页', () {
    test('默认书架，4 个合法值可写入读回', () {
      expect(AppConfig.instance.defaultHomePage, 'bookshelf');
      for (final value in ['bookshelf', 'explore', 'rss', 'my']) {
        AppConfig.instance.defaultHomePage = value;
        expect(AppConfig.instance.defaultHomePage, value);
      }
    });

    test('兼容旧配置 discovery，映射到主页面消费的 explore', () {
      AppConfig.instance.defaultHomePage = 'discovery';
      expect(AppConfig.instance.defaultHomePage, 'explore');
    });
  });

  group('仅 WiFi 加载封面', () {
    test('未开启限制时任何网络都加载', () {
      expect(
        shouldLoadCoverImage(
          widgetOnlyWifi: false,
          configOnlyWifi: false,
          isWifi: false,
        ),
        isTrue,
      );
    });

    test('全局开关开启后，非 WiFi 不加载、WiFi 才加载', () {
      expect(
        shouldLoadCoverImage(
          widgetOnlyWifi: false,
          configOnlyWifi: true,
          isWifi: false,
        ),
        isFalse,
      );
      expect(
        shouldLoadCoverImage(
          widgetOnlyWifi: false,
          configOnlyWifi: true,
          isWifi: true,
        ),
        isTrue,
      );
    });

    test('widget 级限制与全局开关取并集', () {
      expect(
        shouldLoadCoverImage(
          widgetOnlyWifi: true,
          configOnlyWifi: false,
          isWifi: false,
        ),
        isFalse,
      );
      expect(
        shouldLoadCoverImage(
          widgetOnlyWifi: true,
          configOnlyWifi: true,
          isWifi: true,
        ),
        isTrue,
      );
    });
  });

  group('自动备份上传 WebDAV', () {
    test('范围为本地、开关关闭、局域网传输都不上传', () {
      expect(
        shouldUploadBackupToWebDav(
          backupScope: 'local',
          autoBackupWebDav: true,
          lanTransfer: false,
        ),
        isFalse,
      );
      expect(
        shouldUploadBackupToWebDav(
          backupScope: 'local_webdav',
          autoBackupWebDav: false,
          lanTransfer: false,
        ),
        isFalse,
      );
      expect(
        shouldUploadBackupToWebDav(
          backupScope: 'local_webdav',
          autoBackupWebDav: true,
          lanTransfer: true,
        ),
        isFalse,
      );
    });

    test('三个条件同时满足才上传', () {
      expect(
        shouldUploadBackupToWebDav(
          backupScope: 'local_webdav',
          autoBackupWebDav: true,
          lanTransfer: false,
        ),
        isTrue,
      );
    });
  });

  group('我的页两个服务开关', () {
    test('默认保持原有行为（两个服务都随应用启用）', () {
      expect(AppConfig.instance.autoTaskServiceEnable, isTrue);
      expect(AppConfig.instance.mcpServiceEnable, isTrue);
    });

    test('可分别关闭并持久化，互不影响', () {
      AppConfig.instance.autoTaskServiceEnable = false;
      AppConfig.instance.mcpServiceEnable = false;
      expect(AppConfig.instance.autoTaskServiceEnable, isFalse);
      expect(AppConfig.instance.mcpServiceEnable, isFalse);
      AppConfig.instance.autoTaskServiceEnable = true;
      expect(AppConfig.instance.mcpServiceEnable, isFalse);
    });

    test('MCP 只在开关开启且 Web 服务运行时启动', () {
      expect(
        shouldStartMcpServer(mcpEnabled: true, webServiceRunning: true),
        isTrue,
      );
      expect(
        shouldStartMcpServer(mcpEnabled: false, webServiceRunning: true),
        isFalse,
      );
      expect(
        shouldStartMcpServer(mcpEnabled: true, webServiceRunning: false),
        isFalse,
      );
    });
  });
}
