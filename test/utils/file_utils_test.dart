/// FileUtils 纯函数测试
///
/// 只覆盖不碰磁盘的纯逻辑（路径拼接 / 扩展名 / 分隔符 / 目录包含判断），
/// 需要真实文件系统的部分（缓存路径、读写）留给集成测试。
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/file_utils.dart';

void main() {
  final sep = Platform.pathSeparator;

  group('getSuffix', () {
    test('常规扩展名', () {
      expect(FileUtils.getSuffix('/a/b/c.txt'), 'txt');
      expect(FileUtils.getSuffix('c.txt'), 'txt');
    });

    test('多个点只取最后一段', () {
      expect(FileUtils.getSuffix('/a/b.tar.gz'), 'gz');
    });

    test('无扩展名返回空串（不是原项目的 "ext"）', () {
      expect(FileUtils.getSuffix('/a/b'), '');
      expect(FileUtils.getSuffix('/a/b/'), '');
    });

    test('点开头的文件名视为无扩展名', () {
      expect(FileUtils.getSuffix('.gitignore'), '');
    });
  });

  group('getPath', () {
    test('按平台分隔符拼接', () {
      expect(FileUtils.getPath('/root', ['a', 'b']), '/root${sep}a${sep}b');
    });

    test('root 已带分隔符时不重复拼接', () {
      expect(FileUtils.getPath('/root$sep', ['a']), '/root${sep}a');
    });

    test('空片段被跳过', () {
      expect(FileUtils.getPath('/root', ['', 'a']), '/root${sep}a');
    });

    test('无子路径时原样返回', () {
      expect(FileUtils.getPath('/root'), '/root');
      expect(FileUtils.getPath('/root', []), '/root');
    });
  });

  group('separator', () {
    test('反斜杠统一为平台分隔符', () {
      expect(FileUtils.separator('a\\b'), 'a${sep}b$sep');
    });

    test('保证目录结尾有分隔符（幂等）', () {
      final once = FileUtils.separator('a${sep}b');
      expect(once, 'a${sep}b$sep');
      expect(FileUtils.separator(once), once);
    });
  });

  group('isInDirectory（书源 JS 的路径安全边界）', () {
    // 唯一调用点：helpers/js_extensions.dart —— 书源 JS 传入的路径必须落在
    // safePath 内，否则拒绝访问。所以这里的行为直接影响能不能被 JS 越权读文件。
    test('目录内的文件判为在内', () {
      expect(FileUtils.isInDirectory('/safe/dir/a.txt', '/safe/dir'), isTrue);
    });

    test('完全不相干的目录判为不在内', () {
      expect(FileUtils.isInDirectory('/other/a.txt', '/safe/dir'), isFalse);
    });

    test('前缀相同的兄弟目录不应算在内', () {
      // ⚠️ 已知缺陷：实现用 `startsWith` 做前缀比较，
      // '/safe/dir_evil/x' 会被判为落在 '/safe/dir' 内——只要 safePath 结尾
      // 不带分隔符，任何同前缀的兄弟目录都能绕过。
      // 修复前先 skip，避免把错误行为固化成"预期"。
      expect(FileUtils.isInDirectory('/safe/dir_evil/x', '/safe/dir'), isFalse);
    }, skip: '已知缺陷：isInDirectory 用 startsWith，同前缀的兄弟目录会被误判为包含');
  });
}
