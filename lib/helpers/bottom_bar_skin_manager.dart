/// 底栏图集管理（对应上游 help/BottomBarSkinManager.kt）
///
/// 图集存放在应用文件根目录的 `bottomBarSkins/<名称>/` 下，每个槽位最多
/// 两张图：`{slot}_selected.png` 与 `{slot}_normal.png`。当前启用哪一个
/// 由 `AppConfig.bottomBarSkin` 持久化；空串 = 使用内置 Material 图标。
///
/// 与上游一致：任意图片（含 SVG）落盘前都统一成最长边 512px 的 PNG
///（对应上游 `writePng()` 的 `SvgUtils.createBitmap` / `Bitmap.createScaledBitmap`
/// + `compress(PNG, 100)`）。磁盘上始终是 `{slot}_selected.png` /
/// `{slot}_normal.png`，导出分享的 zip 与上游互通，也避免超大原图拖慢底栏。
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';

import '../constants/event_bus.dart';
import '../helpers/config/app_config.dart';
import '../utils/app_paths.dart';
import '../utils/svg_utils.dart';
import 'bottom_bar_skin_format.dart';

class BottomBarSkinManager {
  BottomBarSkinManager._();

  static final BottomBarSkinManager instance = BottomBarSkinManager._();

  /// 启动后缓存根目录，供 build 期间的同步查找使用
  String? _rootPath;

  Future<String> init() async {
    final path = await AppPaths.sub('bottomBarSkins');
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _rootPath = path;
    return path;
  }

  String get active => AppConfig.instance.bottomBarSkin;

  set active(String name) {
    AppConfig.instance.bottomBarSkin = name;
    postEvent(EventBus.bottomBarSkin, '');
  }

  /// 仅供测试注入根路径，避免依赖真实文件系统
  void setRootForTest(String path) => _rootPath = path;

  Directory skinDir(String name) => Directory(
        '$_rootPath${Platform.pathSeparator}$name',
      );

  List<String> listSync() {
    final root = _rootPath;
    if (root == null) return const <String>[];
    final dir = Directory(root);
    if (!dir.existsSync()) return const <String>[];
    final names = dir
        .listSync()
        .whereType<Directory>()
        .map((d) => d.path.split(Platform.pathSeparator).last)
        .where((name) => !name.startsWith('.'))
        .toList()
      ..sort();
    return names;
  }

  bool hasSkin(String name) =>
      name.isNotEmpty && _rootPath != null && skinDir(name).existsSync();

  /// 返回要显示的图标文件与是否需要淡化。
  ///
  /// 未选图缺失时回退到选中图 + 40% 透明度（上游 alpha 102 ≈ 0.4）；
  /// 图集未启用 / 文件缺失则返回 null，由调用方画内置图标。
  ({File file, bool faded})? resolveIconSync(String slot, bool isSelected) {
    if (slot.isEmpty || !hasSkin(active)) return null;
    final dir = skinDir(active);
    final selected = File(
      '${dir.path}${Platform.pathSeparator}'
      '${bottomBarSkinIconFileName(slot, selected: true)}',
    );
    if (!selected.existsSync()) return null;
    if (isSelected) return (file: selected, faded: false);
    final normal = File(
      '${dir.path}${Platform.pathSeparator}'
      '${bottomBarSkinIconFileName(slot, selected: false)}',
    );
    if (normal.existsSync()) return (file: normal, faded: false);
    return (file: selected, faded: true);
  }

  /// 读取 zip 内的图片条目：安全 basename -> 字节。
  ///
  /// 对应上游 BottomBarSkinArchive 的四道限额（总包 / 单条目 / 解压总量 /
  /// 条目数），防止超大或恶意压缩包把内存打爆；同名条目追加 " (2)" 去重。
  /// SVG 条目在这里就经 `SvgUtils` 渲染成 512px PNG 并换成 `.png` 名字，
  /// 等价于上游 `writePng()` 对 svg 的处理；渲染失败则跳过该条目。
  static Future<Map<String, Uint8List>> readZipImages(String zipPath) async {
    final bytes = File(zipPath).readAsBytesSync();
    if (bytes.length > maxSkinArchiveBytes) {
      throw const FormatException('zip too large');
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final images = <String, Uint8List>{};
    var total = 0;
    for (final entry in archive.files) {
      if (!entry.isFile || images.length >= maxSkinEntries) continue;
      final base = bottomBarSkinImageBaseName(entry.name);
      if (base == null) continue;
      final size = entry.size;
      if (size <= 0 || size > maxSkinEntryBytes) continue;
      total += size;
      if (total > maxSkinTotalBytes) break;
      final content = entry.content;
      if (content.isEmpty) continue;
      final isSvg = base.toLowerCase().endsWith('.svg');
      final name = isSvg ? bottomBarSkinAsPngName(base) : base;
      late final Uint8List data;
      if (isSvg) {
        final png = await SvgUtils.createImageFromBytes(
          Uint8List.fromList(content),
          bottomBarSkinStoredIconSize,
          bottomBarSkinStoredIconSize,
        );
        if (png == null || png.isEmpty) continue;
        data = png;
      } else {
        data = Uint8List.fromList(content);
      }
      var unique = name;
      var i = 2;
      while (images.containsKey(unique)) {
        final dot = name.lastIndexOf('.');
        unique = dot > 0
            ? '${name.substring(0, dot)} ($i)${name.substring(dot)}'
            : '$name ($i)';
        i++;
      }
      images[unique] = data;
    }
    return images;
  }

  /// 按文件名智能预填分配结果（对应上游 parseEntryName 的用途）。
  static ({
    Map<String, Uint8List> selected,
    Map<String, Uint8List> normal,
  }) autoAssign(Map<String, Uint8List> images) {
    final selected = <String, Uint8List>{};
    final normal = <String, Uint8List>{};
    for (final entry in images.entries) {
      final parsed = parseBottomBarSkinEntry(entry.key);
      if (parsed == null) continue;
      (parsed.selected ? selected : normal)[parsed.slot] = entry.value;
    }
    return (selected: selected, normal: normal);
  }

  /// 把任意位图统一成「最长边 512px 的 PNG」，对应上游
  /// `BottomBarSkinManager.writePng()` 的位图分支：解码 → 等比缩放到
  /// maxSide<=512 → `compress(Bitmap.CompressFormat.PNG, 100)`。
  ///
  /// 解码失败（损坏图、测试桩、平台解码器不支持的格式）时**原样返回**，
  /// 让导入流程继续；Flutter 的 `Image.file` 仍按内容自行处理。
  static Future<Uint8List> normalizeIconBytes(Uint8List bytes) async {
    ui.Codec? codec;
    ui.Image? source;
    ui.Image? stored;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      source = frame.image;
      final maxSide = math.max(source.width, source.height);
      final scale = maxSide > bottomBarSkinStoredIconSize
          ? bottomBarSkinStoredIconSize / maxSide
          : 1.0;
      final width = scale < 1.0
          ? (source.width * scale)
              .round()
              .clamp(1, bottomBarSkinStoredIconSize)
          : source.width;
      final height = scale < 1.0
          ? (source.height * scale)
              .round()
              .clamp(1, bottomBarSkinStoredIconSize)
          : source.height;
      if (scale < 1.0) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawImageRect(
          source,
          ui.Rect.fromLTWH(
            0,
            0,
            source.width.toDouble(),
            source.height.toDouble(),
          ),
          ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        final picture = recorder.endRecording();
        stored = await picture.toImage(width, height);
        picture.dispose();
      } else {
        stored = source;
      }
      final data = await stored.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return bytes;
      final png =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (png.isEmpty) return bytes;
      // 与上游 writePng 的 MAX_ENTRY_BYTES 校验一致
      if (png.length > maxSkinEntryBytes) {
        throw const FormatException('encoded image too large');
      }
      return png;
    } catch (e) {
      if (e is FormatException) rethrow;
      return bytes;
    } finally {
      if (stored != null && !identical(stored, source)) stored.dispose();
      source?.dispose();
      codec?.dispose();
    }
  }

  /// 落盘一套图集，返回最终名称。至少需要一个槽位的选中图。
  ///
  /// [editName] 表示编辑既有图集（对应上游 `saveSkin` 的 editName）：名称
  /// 不变时原地覆盖；改名时先写新目录、成功后删除旧目录，写入失败不会破坏
  /// 原图集。不传时按导入处理，重名自动追加序号。
  Future<String> importSkin({
    required String desiredName,
    required Map<String, Uint8List> selected,
    Map<String, Uint8List> normal = const <String, Uint8List>{},
    String? editName,
  }) async {
    if (selected.isEmpty) {
      throw ArgumentError('至少为一个按钮设置选中图');
    }
    final root = _rootPath ?? await init();
    final existing = listSync();
    final sanitized = sanitizeBottomBarSkinName(desiredName);
    final sameName = editName != null && sanitized == editName;
    final name = sameName
        ? editName
        : uniqueBottomBarSkinName(desiredName, existing);
    final dir = Directory(
      '$root${Platform.pathSeparator}$name',
    );
    await dir.create(recursive: true);
    // 原地覆盖前清掉旧图，避免编辑时移除的槽位残留旧图标
    if (sameName) {
      for (final old in canonicalSkinFiles(name)) {
        await old.delete();
      }
    }
    for (final slot in bottomBarSkinSlots) {
      final bytes = selected[slot];
      if (bytes == null) continue;
      final stored = await normalizeIconBytes(bytes);
      await File(
        '${dir.path}${Platform.pathSeparator}'
        '${bottomBarSkinIconFileName(slot, selected: true)}',
      ).writeAsBytes(stored);
      final normalBytes = normal[slot];
      if (normalBytes != null) {
        final storedNormal = await normalizeIconBytes(normalBytes);
        await File(
          '${dir.path}${Platform.pathSeparator}'
          '${bottomBarSkinIconFileName(slot, selected: false)}',
        ).writeAsBytes(storedNormal);
      }
    }
    if (editName != null && name != editName) {
      final oldDir = skinDir(editName);
      if (await oldDir.exists()) await oldDir.delete(recursive: true);
      if (active == editName) {
        active = name; // setter 会发事件刷新底栏
        return name;
      }
    }
    if (editName != null) postEvent(EventBus.bottomBarSkin, '');
    return name;
  }

  /// 图集内的规范文件（对应上游 canonicalSkinFiles）。
  List<File> canonicalSkinFiles(String name) {
    final dir = skinDir(name);
    final files = <File>[];
    for (final slot in bottomBarSkinSlots) {
      for (final isSelected in const <bool>[true, false]) {
        final file = File(
          '${dir.path}${Platform.pathSeparator}'
          '${bottomBarSkinIconFileName(slot, selected: isSelected)}',
        );
        if (file.existsSync()) files.add(file);
      }
    }
    return files;
  }

  /// 导出为 zip 字节（对应上游 buildZipBytes）。
  ///
  /// 三道限额与上游一致：单条目 / 解压总量 / 打包后大小。
  Future<Uint8List> buildZipBytes(String name) async {
    final files = canonicalSkinFiles(name);
    if (files.isEmpty) throw const FormatException('empty skin');
    final archive = Archive();
    var total = 0;
    for (final file in files) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxSkinEntryBytes) {
        throw const FormatException('invalid image size');
      }
      total += bytes.length;
      if (total > maxSkinTotalBytes) {
        throw const FormatException('skin too large');
      }
      archive.addFile(ArchiveFile(
        file.path.split(Platform.pathSeparator).last,
        bytes.length,
        bytes,
      ));
    }
    final encoded = ZipEncoder().encode(archive);
    if (encoded.length > maxSkinArchiveBytes) {
      throw const FormatException('skin zip too large');
    }
    return Uint8List.fromList(encoded);
  }

  /// 写一份分享用 zip 到缓存目录（对应上游 cacheShareZip）。
  Future<File> cacheShareZip(String name) async {
    final bytes = await buildZipBytes(name);
    final root = Directory(await AppPaths.cacheDir);
    if (!await root.exists()) await root.create(recursive: true);
    final dir = Directory(
      '${root.path}${Platform.pathSeparator}bottomBarSkinShare',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    final file = File(
      '${dir.path}${Platform.pathSeparator}bottom-bar-skin.zip',
    );
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<void> delete(String name) async {
    if (!hasSkin(name)) return;
    if (active == name) active = '';
    await skinDir(name).delete(recursive: true);
    postEvent(EventBus.bottomBarSkin, '');
  }
}
