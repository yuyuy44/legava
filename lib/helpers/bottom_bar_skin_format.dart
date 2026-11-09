/// 底栏图集的纯文件名逻辑（对应上游 BottomBarSkinFormat.kt）
///
/// 图集 = 一组图片 zip，导入后分配到 4 个底栏槽位。上游槽位名是
/// bookshelf / home / notes / settings，本端 MainTab 是
/// bookshelf / explore / rss / my，按顺序一一对应。
library;

/// 被底栏使用的 4 个槽位（顺序与上游一致）
const List<String> bottomBarSkinSlots = [
  'bookshelf',
  'home',
  'notes',
  'settings',
];

/// 允许的位图后缀（不含点）。上游额外支持 svg，本端没有 SVG 渲染通道，
/// 导入时跳过并提示，避免做出「选了却不显示」的假选项。
const List<String> bottomBarSkinImageExts = [
  'png',
  'jpg',
  'jpeg',
  'webp',
  'bmp',
  'gif',
];

/// 本端 MainTab 名 -> 上游槽位名
String bottomBarSkinSlotForTab(String tabName) => switch (tabName) {
      'bookshelf' => 'bookshelf',
      'explore' => 'home',
      'rss' => 'notes',
      'my' => 'settings',
      _ => '',
    };

String _baseName(String name) => name
    .replaceAll('\\', '/')
    .split('/')
    .last
    .toLowerCase();

/// 是否是允许导入的位图文件名
bool isBottomBarSkinImage(String name) {
  final file = _baseName(name);
  final dot = file.lastIndexOf('.');
  if (dot <= 0 || dot == file.length - 1) return false;
  return bottomBarSkinImageExts.contains(file.substring(dot + 1));
}

/// 解析 `bookshelf_selected.png` / `home_normal.jpg` 这类条目名。
/// 非图片、非法或未知槽位返回 null（供 zip 智能预填用）。
({String slot, bool selected})? parseBottomBarSkinEntry(String name) {
  if (!isBottomBarSkinImage(name)) return null;
  final file = _baseName(name);
  final dot = file.lastIndexOf('.');
  final base = file.substring(0, dot);
  final String slot;
  final bool selected;
  if (base.endsWith('_selected')) {
    slot = base.substring(0, base.length - '_selected'.length);
    selected = true;
  } else if (base.endsWith('_normal')) {
    slot = base.substring(0, base.length - '_normal'.length);
    selected = false;
  } else {
    return null;
  }
  if (!bottomBarSkinSlots.contains(slot)) return null;
  return (slot: slot, selected: selected);
}

/// 清洗图集名：去掉文件系统非法字符，空白回退 `skin`。
String sanitizeBottomBarSkinName(String desired) {
  final cleaned = desired
      .replaceAll(RegExp(r'[\x00-\x1F\x7F\\/:*?"<>|]'), '_')
      .trim()
      .replaceAll(RegExp(r'^\.+|\.+$'), '')
      .trim();
  final value = cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
  return value.isEmpty ? 'skin' : value;
}

/// 重名时追加 " (2)"、" (3)" …
String uniqueBottomBarSkinName(String desired, List<String> existing) {
  final base = sanitizeBottomBarSkinName(desired);
  if (!existing.contains(base)) return base;
  var i = 2;
  while (true) {
    final candidate = '$base ($i)';
    if (!existing.contains(candidate)) return candidate;
    i++;
  }
}

/// 落盘后的图标文件名（统一 .png 后缀，字节原样保留；Flutter 的
/// Image.file 按内容解码，不依赖扩展名）
String bottomBarSkinIconFileName(String slot, {required bool selected}) =>
    '${slot}_${selected ? 'selected' : 'normal'}.png';

/// 取 zip 条目的安全 basename；非法路径 / 非位图返回 null。
///
/// 图集落盘时一律用 [bottomBarSkinIconFileName] 生成的文件名，不直接采用
/// 条目路径，因此天然不存在 Zip Slip；这里仍做校验，用于去重与列表展示。
String? bottomBarSkinImageBaseName(String name) {
  final base = name.replaceAll('\\', '/').split('/').last;
  if (base.isEmpty || base == '.' || base == '..' || base.contains('\x00')) {
    return null;
  }
  return isBottomBarSkinImage(base) ? base : null;
}

/// zip 限额（对应上游 BottomBarSkinArchive.kt:13-16）
const int maxSkinArchiveBytes = 16 * 1024 * 1024;
const int maxSkinEntryBytes = 8 * 1024 * 1024;
const int maxSkinTotalBytes = 32 * 1024 * 1024;
const int maxSkinEntries = 64;
