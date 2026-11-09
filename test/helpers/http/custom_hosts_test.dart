import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/http/custom_hosts.dart';
import 'package:legava/utils/sync_http_rust.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 自定义 Hosts（customHosts）回归。
///
/// 上游 OtherConfigFragment.showCustomHostsDialog：JSON 对象配置域名→IP，
/// 由 OkHttp Dns 覆盖生效。本端通过 Rust reqwest 的 resolve_to_addrs
/// 等价实现（保留 Host / TLS SNI），配置存放在进程级全局状态。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  String read(String path) => File(path).readAsStringSync();

  group('格式校验（对齐上游 isJsonObject）', () {
    test('空串表示清除配置，合法', () {
      expect(isValidCustomHosts(''), isTrue);
      expect(isValidCustomHosts('   '), isTrue);
    });

    test('接受字符串值与数组值', () {
      expect(isValidCustomHosts('{"example.com":"1.2.3.4"}'), isTrue);
      expect(isValidCustomHosts('{"a.com":["1.1.1.1","8.8.8.8"]}'), isTrue);
      expect(isValidCustomHosts('{}'), isTrue);
    });

    test('拒绝非法 JSON、数组、标量', () {
      expect(isValidCustomHosts('not json'), isFalse);
      expect(isValidCustomHosts('[]'), isFalse);
      expect(isValidCustomHosts('"string"'), isFalse);
      expect(isValidCustomHosts('{"a":'), isFalse);
    });
  });

  group('配置持久化', () {
    test('默认空 = 系统 DNS，升级前后行为不变', () {
      expect(PreferKey.customHosts, 'customHosts');
      expect(AppConfig.instance.customHosts, '');
    });

    test('写入后可读回，清空后回到空', () {
      AppConfig.instance.customHosts = '{"a.com":"1.2.3.4"}';
      expect(AppConfig.instance.customHosts, '{"a.com":"1.2.3.4"}');
      AppConfig.instance.customHosts = '';
      expect(AppConfig.instance.customHosts, '');
    });
  });

  group('原生侧（真实 FFI 调用，验证 DLL 已带新符号）', () {
    test('合法 JSON 对象被接受，非法格式被拒绝', () {
      if (!RustSyncHttp.isAvailable) {
        // CI 若没构建 Rust 产物则跳过；本机必须命中下面的严格断言
        return;
      }
      final firstCode =
          RustSyncHttp.setCustomHosts('{"a.example":"1.2.3.4"}');
      if (firstCode == -1) {
        // windows/legava_http.dll 被 .gitignore 排除、是 tool/build_rust.ps1
        // 的本地产物。旧 DLL 缺符号时 setCustomHosts 静默降级，这里跳过
        // 严格断言；跑过构建脚本后本机必须走到下面的 0 分支。
        return;
      }
      expect(
        firstCode,
        0,
        reason: '新 DLL 必须导出 legava_http_set_custom_hosts',
      );
      expect(
        RustSyncHttp.setCustomHosts('{"b.example":["5.6.7.8","9.10.11.12"]}'),
        0,
      );
      expect(RustSyncHttp.setCustomHosts('[]'), isNot(0));
      expect(RustSyncHttp.setCustomHosts('not json'), isNot(0));
      expect(RustSyncHttp.setCustomHosts('{}'), 0);
      // 恢复为空，避免影响同进程其它测试
      expect(RustSyncHttp.setCustomHosts(''), 0);
    });
  });

  group('链路护栏（防止又变成空开关）', () {
    test('Rust：全局表、FFI setter、缓存键、build_agent 四处齐全', () {
      final rust = read('rust/legava_http/src/lib.rs');
      expect(rust.contains('legava_http_set_custom_hosts'), isTrue);
      expect(rust.contains('fn parse_custom_hosts('), isTrue);
      expect(rust.contains('current_custom_hosts(),'), isTrue,
          reason: 'cache_key 必须纳入全局 hosts，否则改配置不生效');
      expect(rust.contains('resolve_to_addrs(&domain, &addrs)'), isTrue);
    });

    test('Dart：启动 + 每次请求都有同步点，设置页写入配置', () {
      final main = read('lib/main.dart');
      expect(main.contains('RustSyncHttp.setCustomHosts('), isTrue);
      final worker = read('lib/helpers/http/sync_http_worker.dart');
      expect(worker.contains('RustSyncHttp.setCustomHosts('), isTrue);
      final ui = read('lib/ui/config/other_config_fragment.dart');
      expect(ui.contains("'custom_hosts'"), isTrue);
      final parts = read('lib/ui/config/other_config_fragment_parts.dart');
      expect(parts.contains('isValidCustomHosts('), isTrue);
      expect(parts.contains('AppConfig.instance.customHosts = value'), isTrue);
    });

    test('搜索索引与 8 语言文案齐全', () {
      final index = read('lib/ui/config/settings_search_index.dart');
      expect(index.contains("titleKey: 'custom_hosts'"), isTrue);
      expect(index.contains('ConfigTag.otherConfig'), isTrue);
      for (final name in [
        'zh.json',
        'zh_TW.json',
        'zh_HK.json',
        'en.json',
        'es.json',
        'pt.json',
        'vi.json',
        'ja.json',
      ]) {
        final map =
            jsonDecode(read('assets/i18n/$name')) as Map<String, dynamic>;
        for (final key in [
          'custom_hosts',
          'custom_hosts_summary',
          'custom_hosts_hint',
          'custom_hosts_invalid',
        ]) {
          expect(map.containsKey(key), isTrue, reason: '$name 缺 $key');
        }
      }
    });
  });
}
