import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../constants/prefer_key.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/config/read_book_config.dart';
import '../../utils/app_paths.dart';

/// 阅读背景图 / 封面字体的备份还原（对应上游 BackupMedia 的图片与字体部分）
///
/// 上游把背景存成 `bg/<文件名>`、字体存成根 `coverFont.ttf`，但本端 UI 保存的
/// 是绝对路径、跨端必然失效。这里用「内容寻址 JSON + 恢复时落到统一目录」：
/// 文件按内容 MD5 命名搬过去，配置里的路径由本端已有的 `initConfigs`/basename
/// 回退机制找回，字体则在 config.xml 恢复时改写为新路径。
class MediaAssetsBackup {
  MediaAssetsBackup._();

  static const String fileName = 'mediaAssets.json';
  static const String groupBg = 'bg';
  static const String groupFont = 'font';

  /// 从配置里收集被引用的自定义图片背景路径（bgType==2）
  ///
  /// 纯函数便于单测：三对 (type, value)，type==2 且 value 非空即收集。
  static Set<String> collectBackgroundPaths(
    Iterable<Map<String, dynamic>> configs,
  ) {
    final result = <String>{};
    for (final config in configs) {
      for (final entry in [
        (config['bgType'], config['bgStr']),
        (config['bgTypeNight'], config['bgStrNight']),
        (config['bgTypeEInk'], config['bgStrEInk']),
      ]) {
        final type = entry.$1;
        final value = entry.$2;
        if (type == 2 && value is String && value.isNotEmpty) {
          result.add(value);
        }
      }
    }
    return result;
  }

  /// 内容寻址文件名：内容 MD5 + 保留合法扩展名
  static String contentFileName(String path, List<int> bytes) {
    final digest = md5.convert(bytes).toString();
    final rawExt = path.contains('.')
        ? path.substring(path.lastIndexOf('.') + 1).toLowerCase()
        : 'bin';
    final ext = RegExp(r'^[a-z0-9]{1,6}$').hasMatch(rawExt) ? rawExt : 'bin';
    return '$digest.$ext';
  }

  /// 清单里的文件名必须形如 `<32位hex>.<ext>`，防路径穿越
  static bool isSafeAssetName(String name) =>
      RegExp(r'^[0-9a-f]{32}\.[a-z0-9]{1,6}$').hasMatch(name);

  /// 导出：把背景图与封面字体写成内容寻址 base64 映射
  static Future<void> write(String path) async {
    final configs = <Map<String, dynamic>>[];
    for (final c in ReadBookConfig.configList) {
      configs.add(c.toJson());
    }
    final share = ReadBookConfig.shareConfig;
    if (share != null) configs.add(share.toJson());

    final bgMap = <String, String>{};
    for (final filePath in collectBackgroundPaths(configs)) {
      try {
        final file = File(filePath);
        if (!await file.exists()) continue;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        bgMap[contentFileName(filePath, bytes)] = base64Encode(bytes);
      } catch (_) {}
    }

    final fontMap = <String, String>{};
    final fontPath = AppConfig.instance.prefs.getString(PreferKey.coverFont);
    if (fontPath != null && fontPath.isNotEmpty) {
      try {
        final file = File(fontPath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            fontMap[contentFileName(fontPath, bytes)] = base64Encode(bytes);
          }
        }
      } catch (_) {}
    }

    if (bgMap.isEmpty && fontMap.isEmpty) return;
    await File('$path/$fileName').writeAsString(
      jsonEncode({groupBg: bgMap, groupFont: fontMap}),
    );

    // 同时写上游可识别的物理布局（bg/ 目录 + 根 coverFont.ttf），
    // 让本端备份在上游 Legado 上恢复时背景/字体也不丢。
    final bgOut = Directory('$path/bg');
    if (bgMap.isNotEmpty && !await bgOut.exists()) {
      await bgOut.create(recursive: true);
    }
    for (final filePath in collectBackgroundPaths([
      for (final c in ReadBookConfig.configList) c.toJson(),
      if (ReadBookConfig.shareConfig != null) ReadBookConfig.shareConfig!.toJson(),
    ])) {
      try {
        final file = File(filePath);
        if (!await file.exists()) continue;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        await File('${bgOut.path}/${contentFileName(filePath, bytes)}')
            .writeAsBytes(bytes);
      } catch (_) {}
    }
    if (fontMap.isNotEmpty) {
      final fontPathSrc = AppConfig.instance.prefs.getString(PreferKey.coverFont);
      if (fontPathSrc != null && await File(fontPathSrc).exists()) {
        try {
          await File(fontPathSrc).copy('$path/coverFont.ttf');
        } catch (_) {}
      }
    }
  }

  /// 恢复：把文件落到 AppPaths.bgDir / fontDir，返回字体新路径（若有）
  ///
  /// 优先读本端 `mediaAssets.json`；不存在时回退读上游备份包的物理布局
  /// （`bg/` 目录 + 根 `coverFont.ttf`），实现跨端互通。
  static Future<String?> restore(String dir) async {
    final manifest = File('$dir/$fileName');
    if (!await manifest.exists()) {
      return _restoreUpstreamLayout(dir);
    }
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(await manifest.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }

    final bgRoot = await AppPaths.bgDir;
    final bgMap = decoded[groupBg];
    if (bgMap is Map<String, dynamic>) {
      for (final entry in bgMap.entries) {
        if (!isSafeAssetName(entry.key) || entry.value is! String) continue;
        try {
          final bytes = base64Decode(entry.value as String);
          if (bytes.isEmpty) continue;
          await File('$bgRoot/${entry.key}').writeAsBytes(bytes);
        } catch (_) {}
      }
    }

    final fontRoot = await AppPaths.fontDir;
    String? restoredFont;
    final fontMap = decoded[groupFont];
    if (fontMap is Map<String, dynamic>) {
      for (final entry in fontMap.entries) {
        if (!isSafeAssetName(entry.key) || entry.value is! String) continue;
        try {
          final bytes = base64Decode(entry.value as String);
          if (bytes.isEmpty) continue;
          restoredFont = '$fontRoot/${entry.key}';
          await File(restoredFont).writeAsBytes(bytes);
        } catch (_) {}
      }
    }
    return restoredFont;
  }

  /// 上游物理布局兼容：读 `bg/` 目录与根 `coverFont.ttf`
  ///
  /// ZIP 解压时这些条目已被解到 [dir]（见 restore.dart:_extractZip），
  /// 这里把它们安装到本端统一目录；背景配置是纯文件名，initConfigs
  /// 会在 bgDir 里按 basename 找到，无需改写 JSON。
  static Future<String?> _restoreUpstreamLayout(String dir) async {
    final bgRoot = await AppPaths.bgDir;
    final bgDir = Directory('$dir/bg');
    if (await bgDir.exists()) {
      await for (final entity in bgDir.list(recursive: true)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        // 只接受安全文件名（上游是 <md5>.<ext> 或普通文件名）
        if (!RegExp(r'^[A-Za-z0-9_\-.]+\.[a-zA-Z0-9]{2,6}$').hasMatch(name)) {
          continue;
        }
        try {
          await entity.copy('$bgRoot/$name');
        } catch (_) {}
      }
    }

    final fontSource = File('$dir/coverFont.ttf');
    if (!await fontSource.exists()) return null;
    final fontRoot = await AppPaths.fontDir;
    final target = '$fontRoot/coverFont.ttf';
    try {
      await fontSource.copy(target);
      return target;
    } catch (_) {
      return null;
    }
  }

  /// 从备份清单里查某个背景文件名是否随包携带（供配置改写判断）
  static Future<bool> hasBackgroundAsset(String dir, String name) async {
    final manifest = File('$dir/$fileName');
    if (!await manifest.exists()) return false;
    try {
      final decoded = jsonDecode(await manifest.readAsString()) as Map;
      final bgMap = decoded[groupBg];
      return bgMap is Map && bgMap.containsKey(name);
    } catch (_) {
      return false;
    }
  }
}
