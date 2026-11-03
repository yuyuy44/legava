/// 打印某个包在本次 pub 解析后的根目录。
///
/// 用法：`dart tool/package_root.dart <package_name>`
///
/// iOS 构建脚本需要定位 pub 缓存里的插件源码（例如 flutter_qjs_next），
/// 直接读 `.dart_tool/package_config.json` 比猜 `PUB_CACHE` 路径可靠。
library;

import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart tool/package_root.dart <package_name>');
    exit(64);
  }

  final configFile = File('.dart_tool/package_config.json');
  if (!configFile.existsSync()) {
    stderr.writeln('${configFile.path} 不存在，请先执行 flutter pub get');
    exit(1);
  }

  final config =
      jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
  final packages = config['packages'] as List<dynamic>? ?? const [];

  for (final item in packages) {
    final package = item as Map<String, dynamic>;
    if (package['name'] != args.single) continue;

    final rootUri = Uri.parse(package['rootUri'] as String);
    final root = rootUri.isScheme('file')
        ? rootUri.toFilePath()
        : configFile.parent.uri.resolveUri(rootUri).toFilePath();
    stdout.writeln(root);
    return;
  }

  stderr.writeln('未在 ${configFile.path} 中找到包 ${args.single}');
  exit(1);
}
