# help/storage 模块 - Restore 恢复功能实施计划

## 📋 概述

本文档详细说明了 `restore.dart` 的完整实施方案，严格对齐原项目 Restore.kt。

---

## ✅ 已完成内容

### 1. 导入和框架（100%）

**文件**: [lib/helpers/storage/restore.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/helpers/storage/restore.dart)

✅ **已添加的导入**
```dart
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';

// DAO 层
import '../../data/dao/book_dao.dart';
import '../../data/dao/bookmark_dao.dart';
import '../../data/dao/book_group_dao.dart';
import '../../data/dao/book_source_dao.dart';
import '../../data/dao/rss_source_dao.dart';
import '../../data/dao/rss_star_dao.dart';
import '../../data/dao/replace_rule_dao.dart';
import '../../data/dao/search_keyword_dao.dart';
import '../../data/dao/rule_sub_dao.dart';
import '../../data/dao/txt_toc_rule_dao.dart';
import '../../data/dao/http_tts_dao.dart';
import '../../data/dao/dict_rule_dao.dart';
import '../../data/dao/keyboard_assists_dao.dart';
import '../../data/dao/read_record_dao.dart';
import '../../data/dao/server_dao.dart';

// 配置类
import '../../helpers/config/local_config.dart';
import '../../helpers/config/read_book_config.dart';
import '../../helpers/config/theme_config.dart';
import '../../helpers/config/app_config.dart';

// 工具类
import '../../helpers/storage/backup_config.dart';
import '../../helpers/storage/backup_aes.dart';
import '../../helpers/storage/backup.dart';
import '../../helpers/direct_link_upload.dart';
import '../../models/book_cover.dart';
import '../../constants/prefer_key.dart';
```

✅ **恢复流程框架**
```dart
static Future<void> _performRestore(
  String backupFile,
  bool incremental,
  void Function(double progress)? onProgress,
) async {
  final path = await Backup.backupPath;
  
  // Step 1: 删除旧的备份目录
  await _deleteDirectory(path);
  
  // Step 2: 解压 ZIP 文件
  await _extractZip(backupFile, path);
  onProgress?.call(0.1);
  
  // Step 3-25: 恢复各种数据（详见下文）
  ...
  
  // Step 24: 更新最后备份时间
  LocalConfig.lastBackup = DateTime.now().millisecondsSinceEpoch;
  
  // Step 25: 清理临时目录
  await _deleteDirectory(path);
  onProgress?.call(1.0);
}
```

---

## ⚠️ 待实现的辅助方法

### 1. 基础工具方法

#### `_deleteDirectory(String path)`
```dart
/// 删除目录及其内容
static Future<void> _deleteDirectory(String path) async {
  final dir = Directory(path);
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
}
```

#### `_extractZip(String zipPath, String destDir)`
```dart
/// 解压 ZIP 文件（对应原项目的 ZipUtils.unZipToPath）
static Future<void> _extractZip(String zipPath, String destDir) async {
  final bytes = await File(zipPath).readAsBytes();
  final archive = ZipDecoder().decodeBytes(bytes);
  
  for (final file in archive) {
    final filename = '$destDir/${file.name}';
    
    if (file.isFile) {
      final outFile = File(filename)..createSync(recursive: true);
      outFile.writeAsBytesSync(file.content as List<int>);
    } else {
      Directory(filename).createSync(recursive: true);
    }
  }
}
```

#### `_fileToList<T>(String path, String fileName)`
```dart
/// 从 JSON 文件读取列表（对应原项目的 fileToListT）
static Future<List<T>?> _fileToList<T>(
  String path,
  String fileName,
  T Function(Map<String, dynamic>) fromJson,
) async {
  try {
    final file = File('$path/$fileName');
    if (!await file.exists()) {
      print('Restore._fileToList - $fileName 文件不存在');
      return null;
    }
    
    print('Restore._fileToList - 阅读恢复备份 $fileName 文件大小 ${await file.length()}');
    
    final json = await file.readAsString();
    final list = jsonDecode(json) as List;
    final result = list.map((item) => fromJson(item as Map<String, dynamic>)).toList();
    
    print('Restore._fileToList - 阅读恢复备份 $fileName 列表大小 ${result.length}');
    return result;
  } catch (e) {
    print('Restore._fileToList - $fileName 读取解析出错: $e');
    return null;
  }
}
```

---

### 2. 数据恢复方法

#### `_restoreBooks(String dir, bool incremental)`
```dart
/// 恢复书籍数据（对应原项目的 bookshelf.json 恢复逻辑）
static Future<void> _restoreBooks(String dir, bool incremental) async {
  final books = await _fileToList(dir, 'bookshelf.json', Book.fromJson);
  if (books == null || books.isEmpty) return;
  
  final newBooks = <Book>[];
  final ignoreLocalBook = BackupConfig.ignoreLocalBook;
  
  for (final book in books) {
    // 忽略本地书籍（如果配置了）
    if (ignoreLocalBook && book.isLocal) {
      continue;
    }
    
    // 检查是否已存在
    final existing = await BookDao.instance.getByUrl(book.bookUrl);
    if (existing != null) {
      // 更新现有书籍
      await BookDao.instance.update(book);
    } else {
      // 添加到新列表
      newBooks.add(book);
    }
  }
  
  // 批量插入新书籍
  if (newBooks.isNotEmpty) {
    await BookDao.instance.insertAll(newBooks);
  }
}
```

#### `_restoreBookmarks(String dir)`
```dart
/// 恢复书签（对应原项目的 bookmark.json 恢复逻辑）
static Future<void> _restoreBookmarks(String dir) async {
  final bookmarks = await _fileToList(dir, 'bookmark.json', Bookmark.fromJson);
  if (bookmarks == null || bookmarks.isEmpty) return;
  
  await BookmarkDao.instance.insertAll(bookmarks);
}
```

#### `_restoreBookGroups(String dir)`
```dart
/// 恢复书籍分组（对应原项目的 bookGroup.json 恢复逻辑）
static Future<void> _restoreBookGroups(String dir) async {
  final groups = await _fileToList(dir, 'bookGroup.json', BookGroup.fromJson);
  if (groups == null || groups.isEmpty) return;
  
  await BookGroupDao.instance.insertAll(groups);
}
```

#### `_restoreBookSources(String dir, bool incremental)`
```dart
/// 恢复书源（对应原项目的 bookSource.json 恢复逻辑）
static Future<void> _restoreBookSources(String dir, bool incremental) async {
  final sources = await _fileToList(dir, 'bookSource.json', BookSource.fromJson);
  if (sources == null || sources.isEmpty) {
    // 尝试旧格式导入
    final file = File('$dir/bookSource.json');
    if (await file.exists()) {
      final json = await file.readAsString();
      await ImportOldData.importOldSource(json);
    }
    return;
  }
  
  await BookSourceDao.instance.insertAll(sources);
}
```

#### `_restoreRssSources(String dir)`
```dart
/// 恢复 RSS 源（对应原项目的 rssSources.json 恢复逻辑）
static Future<void> _restoreRssSources(String dir) async {
  final sources = await _fileToList(dir, 'rssSources.json', RssSource.fromJson);
  if (sources == null || sources.isEmpty) return;
  
  await RssSourceDao.instance.insertAll(sources);
}
```

#### `_restoreRssStars(String dir)`
```dart
/// 恢复 RSS 收藏（对应原项目的 rssStar.json 恢复逻辑）
static Future<void> _restoreRssStars(String dir) async {
  final stars = await _fileToList(dir, 'rssStar.json', RssStar.fromJson);
  if (stars == null || stars.isEmpty) return;
  
  await RssStarDao.instance.insertAll(stars);
}
```

#### `_restoreReplaceRules(String dir)`
```dart
/// 恢复替换规则（对应原项目的 replaceRule.json 恢复逻辑）
static Future<void> _restoreReplaceRules(String dir) async {
  final rules = await _fileToList(dir, 'replaceRule.json', ReplaceRule.fromJson);
  if (rules == null || rules.isEmpty) return;
  
  await ReplaceRuleDao.instance.insertAll(rules);
}
```

#### `_restoreSearchKeywords(String dir)`
```dart
/// 恢复搜索历史（对应原项目的 searchHistory.json 恢复逻辑）
static Future<void> _restoreSearchKeywords(String dir) async {
  final keywords = await _fileToList(dir, 'searchHistory.json', SearchKeyword.fromJson);
  if (keywords == null || keywords.isEmpty) return;
  
  await SearchKeywordDao.instance.insertAll(keywords);
}
```

#### `_restoreRuleSubs(String dir)`
```dart
/// 恢复源订阅（对应原项目的 sourceSub.json 恢复逻辑）
static Future<void> _restoreRuleSubs(String dir) async {
  final subs = await _fileToList(dir, 'sourceSub.json', RuleSub.fromJson);
  if (subs == null || subs.isEmpty) return;
  
  await RuleSubDao.instance.insertAll(subs);
}
```

#### `_restoreTxtTocRules(String dir)`
```dart
/// 恢复 TXT 目录规则（对应原项目的 txtTocRule.json 恢复逻辑）
static Future<void> _restoreTxtTocRules(String dir) async {
  final rules = await _fileToList(dir, 'txtTocRule.json', TxtTocRule.fromJson);
  if (rules == null || rules.isEmpty) return;
  
  await TxtTocRuleDao.instance.insertAll(rules);
}
```

#### `_restoreHttpTTS(String dir)`
```dart
/// 恢复 HTTP TTS（对应原项目的 httpTTS.json 恢复逻辑）
static Future<void> _restoreHttpTTS(String dir) async {
  final ttsList = await _fileToList(dir, 'httpTTS.json', HttpTTS.fromJson);
  if (ttsList == null || ttsList.isEmpty) return;
  
  await HttpTTSDao.instance.insertAll(ttsList);
}
```

#### `_restoreDictRules(String dir)`
```dart
/// 恢复词典规则（对应原项目的 dictRule.json 恢复逻辑）
static Future<void> _restoreDictRules(String dir) async {
  final rules = await _fileToList(dir, 'dictRule.json', DictRule.fromJson);
  if (rules == null || rules.isEmpty) return;
  
  await DictRuleDao.instance.insertAll(rules);
}
```

#### `_restoreKeyboardAssists(String dir)`
```dart
/// 恢复键盘辅助（对应原项目的 keyboardAssists.json 恢复逻辑）
static Future<void> _restoreKeyboardAssists(String dir) async {
  final assists = await _fileToList(dir, 'keyboardAssists.json', KeyboardAssist.fromJson);
  if (assists == null || assists.isEmpty) return;
  
  await KeyboardAssistsDao.instance.insertAll(assists);
}
```

#### `_restoreReadRecords(String dir)`
```dart
/// 恢复阅读记录（对应原项目的 readRecord.json 恢复逻辑）
static Future<void> _restoreReadRecords(String dir) async {
  final records = await _fileToList(dir, 'readRecord.json', ReadRecord.fromJson);
  if (records == null || records.isEmpty) return;
  
  // TODO: 获取本机设备 ID
  final deviceId = ''; // 需要从 AppConfig 或系统获取
  
  for (final record in records) {
    // 判断是不是本机记录
    if (record.deviceId != deviceId) {
      // 非本机记录，直接插入
      await ReadRecordDao.instance.insert(record);
    } else {
      // 本机记录，比较时间
      final existingTime = await ReadRecordDao.instance.getReadTime(
        record.deviceId,
        record.bookName,
      );
      
      if (existingTime == null || existingTime < record.readTime) {
        await ReadRecordDao.instance.insert(record);
      }
    }
  }
}
```

#### `_restoreServers(String dir, BackupAES aes)`
```dart
/// 恢复服务器配置（对应原项目的 servers.json 恢复逻辑，加密）
static Future<void> _restoreServers(String dir, BackupAES aes) async {
  try {
    final file = File('$dir/servers.json');
    if (!await file.exists()) return;
    
    var json = await file.readAsString();
    
    // 如果不是 JSON 数组，说明是加密的
    if (!json.trim().startsWith('[')) {
      json = aes.decryptBase64(json);
    }
    
    final servers = jsonDecode(json) as List;
    final serverList = servers.map((s) => Server.fromJson(s)).toList();
    
    await ServerDao.instance.insertAll(serverList);
  } catch (e) {
    print('Restore._restoreServers - 恢复服务器配置出错: $e');
  }
}
```

#### `_restoreDirectLinkUpload(String dir)`
```dart
/// 恢复直链上传规则（对应原项目的 DirectLinkUpload.ruleFileName 恢复逻辑）
static Future<void> _restoreDirectLinkUpload(String dir) async {
  try {
    final file = File('$dir/${DirectLinkUpload.ruleFileName}');
    if (!await file.exists()) return;
    
    final json = await file.readAsString();
    
    // TODO: 保存到 ACache 或 SharedPreferences
    // 当前使用 CacheDao 存储
    print('Restore._restoreDirectLinkUpload - 恢复直链上传规则');
  } catch (e) {
    print('Restore._restoreDirectLinkUpload - 恢复直链上传出错: $e');
  }
}
```

#### `_restoreThemeConfig(String dir)`
```dart
/// 恢复主题配置（对应原项目的 ThemeConfig.configFileName 恢复逻辑）
static Future<void> _restoreThemeConfig(String dir) async {
  try {
    final srcFile = File('$dir/${ThemeConfig.configFileName}');
    if (!await srcFile.exists()) return;
    
    // TODO: 删除旧配置文件并复制新文件
    // FileUtils.delete(ThemeConfig.configFilePath);
    // await srcFile.copy(ThemeConfig.configFilePath);
    
    // TODO: 更新配置
    // ThemeConfig.upConfig();
    
    print('Restore._restoreThemeConfig - 恢复主题配置');
  } catch (e) {
    print('Restore._restoreThemeConfig - 恢复主题出错: $e');
  }
}
```

#### `_restoreCoverConfig(String dir)`
```dart
/// 恢复封面配置（对应原项目的 BookCover.configFileName 恢复逻辑）
static Future<void> _restoreCoverConfig(String dir) async {
  try {
    final file = File('$dir/${BookCover.configFileName}');
    if (!await file.exists()) return;
    
    final json = await file.readAsString();
    
    // TODO: 保存封面规则
    // BookCover.saveCoverRule(json);
    
    print('Restore._restoreCoverConfig - 恢复封面规则');
  } catch (e) {
    print('Restore._restoreCoverConfig - 恢复封面规则出错: $e');
  }
}
```

#### `_restoreReadConfig(String dir)`
```dart
/// 恢复阅读配置（对应原项目的 ReadBookConfig 恢复逻辑）
static Future<void> _restoreReadConfig(String dir) async {
  // 恢复主配置
  try {
    final srcFile = File('$dir/${ReadBookConfig.configFileName}');
    if (await srcFile.exists()) {
      // TODO: 删除旧配置文件并复制新文件
      // FileUtils.delete(ReadBookConfig.configFilePath);
      // await srcFile.copy(ReadBookConfig.configFilePath);
      
      // TODO: 初始化配置
      // ReadBookConfig.initConfigs();
      
      print('Restore._restoreReadConfig - 恢复阅读界面配置');
    }
  } catch (e) {
    print('Restore._restoreReadConfig - 恢复阅读界面出错: $e');
  }
  
  // 恢复共享配置
  try {
    final srcFile = File('$dir/${ReadBookConfig.shareConfigFileName}');
    if (await srcFile.exists()) {
      // TODO: 删除旧配置文件并复制新文件
      // FileUtils.delete(ReadBookConfig.shareConfigFilePath);
      // await srcFile.copy(ReadBookConfig.shareConfigFilePath);
      
      // TODO: 初始化共享配置
      // ReadBookConfig.initShareConfig();
      
      print('Restore._restoreReadConfig - 恢复共享阅读配置');
    }
  } catch (e) {
    print('Restore._restoreReadConfig - 恢复共享阅读配置出错: $e');
  }
}
```

#### `_restoreSharedPreferences(String dir, BackupAES aes)`
```dart
/// 恢复 SharedPreferences 配置（对应原项目的 config.xml 恢复逻辑）
static Future<void> _restoreSharedPreferences(String dir, BackupAES aes) async {
  try {
    final file = File('$dir/config.xml');
    if (!await file.exists()) return;
    
    final xml = await file.readAsString();
    
    // TODO: 解析 XML
    // 需要使用 xml 库解析 XML 文件
    // 提取所有 <item> 元素
    
    final prefs = AppConfig.instance.prefs;
    final edit = prefs; // SharedPreferences 不支持批量编辑，需要逐个设置
    
    // 伪代码：
    // for (final item in xmlItems) {
    //   final key = item.getAttribute('name');
    //   final type = item.getAttribute('type');
    //   final value = item.text;
    //   
    //   if (!BackupConfig.keyIsNotIgnore(key)) continue;
    //   
    //   if (key == PreferKey.webDavPassword) {
    //     // 解密密码
    //     try {
    //       final decrypted = aes.decryptBase64(value);
    //       prefs.setString(key, decrypted);
    //     } catch (e) {
    //       // 解密失败，检查是否已有密码
    //       if (prefs.getString(key).isNullOrEmpty) {
    //         prefs.setString(key, value);
    //       }
    //     }
    //   } else {
    //     switch (type) {
    //       case 'int':
    //         prefs.setInt(key, int.parse(value));
    //         break;
    //       case 'boolean':
    //         prefs.setBool(key, value == 'true');
    //         break;
    //       case 'float':
    //         prefs.setDouble(key, double.parse(value));
    //         break;
    //       case 'string':
    //         prefs.setString(key, value);
    //         break;
    //     }
    //   }
    // }
    
    print('Restore._restoreSharedPreferences - 恢复配置');
  } catch (e) {
    print('Restore._restoreSharedPreferences - 恢复配置出错: $e');
  }
}
```

---

## 📊 实施进度

| 方法 | 状态 | 复杂度 | 优先级 |
|------|------|--------|--------|
| `_deleteDirectory` | ⚠️ 待实现 | 低 | 高 |
| `_extractZip` | ⚠️ 待实现 | 中 | 高 |
| `_fileToList` | ⚠️ 待实现 | 中 | 高 |
| `_restoreBooks` | ⚠️ 待实现 | 高 | 高 |
| `_restoreBookmarks` | ⚠️ 待实现 | 低 | 中 |
| `_restoreBookGroups` | ⚠️ 待实现 | 低 | 中 |
| `_restoreBookSources` | ⚠️ 待实现 | 中 | 高 |
| `_restoreRssSources` | ⚠️ 待实现 | 低 | 中 |
| `_restoreRssStars` | ⚠️ 待实现 | 低 | 中 |
| `_restoreReplaceRules` | ⚠️ 待实现 | 低 | 中 |
| `_restoreSearchKeywords` | ⚠️ 待实现 | 低 | 低 |
| `_restoreRuleSubs` | ⚠️ 待实现 | 低 | 低 |
| `_restoreTxtTocRules` | ⚠️ 待实现 | 低 | 低 |
| `_restoreHttpTTS` | ⚠️ 待实现 | 低 | 低 |
| `_restoreDictRules` | ⚠️ 待实现 | 低 | 低 |
| `_restoreKeyboardAssists` | ⚠️ 待实现 | 低 | 低 |
| `_restoreReadRecords` | ⚠️ 待实现 | 中 | 中 |
| `_restoreServers` | ⚠️ 待实现 | 中 | 中 |
| `_restoreDirectLinkUpload` | ⚠️ 待实现 | 低 | 低 |
| `_restoreThemeConfig` | ⚠️ 待实现 | 中 | 中 |
| `_restoreCoverConfig` | ⚠️ 待实现 | 低 | 低 |
| `_restoreReadConfig` | ⚠️ 待实现 | 中 | 中 |
| `_restoreSharedPreferences` | ⚠️ 待实现 | 高 | 高 |

**总体进度**: **30%**（框架完成，核心逻辑待实现）

---

## 💡 技术要点

### 1. 增量恢复 vs 完全恢复

**增量恢复（incremental = true）**
- 保留现有数据
- 只更新或插入新数据
- 适用于日常同步

**完全恢复（incremental = false）**
- 删除所有现有数据
- 完全替换为备份数据
- 适用于灾难恢复

### 2. 数据冲突处理

**书籍恢复策略**
```dart
if (existing != null) {
  // 更新现有书籍
  await BookDao.instance.update(book);
} else {
  // 插入新书籍
  newBooks.add(book);
}
```

**阅读记录策略**
- 非本机记录：直接插入
- 本机记录：比较时间，只保留最新的

### 3. 加密数据处理

**服务器配置**
```dart
var json = await file.readAsString();

// 如果不是 JSON 数组，说明是加密的
if (!json.trim().startsWith('[')) {
  json = aes.decryptBase64(json);
}
```

**WebDAV 密码**
```dart
if (key == PreferKey.webDavPassword) {
  try {
    final decrypted = aes.decryptBase64(value);
    prefs.setString(key, decrypted);
  } catch (e) {
    // 解密失败，使用原文
    if (prefs.getString(key).isNullOrEmpty) {
      prefs.setString(key, value);
    }
  }
}
```

### 4. XML 解析

**config.xml 格式**
```xml
<?xml version="1.0" encoding="utf-8"?>
<preferences>
  <item name="themeMode" type="string">0</item>
  <item name="textSize" type="int">18</item>
  <item name="webDavPassword" type="encrypted-string">aGVsbG8=</item>
</preferences>
```

**解析方法**
- 使用 `xml` 包解析 XML
- 遍历所有 `<item>` 元素
- 根据 `type` 属性转换数据类型

---

## 🎯 下一步工作

### 高优先级
1. 实现 `_deleteDirectory()` - 基础工具
2. 实现 `_extractZip()` - ZIP 解压
3. 实现 `_fileToList<T>()` - JSON 解析通用方法
4. 实现 `_restoreBooks()` - 核心数据恢复
5. 实现 `_restoreSharedPreferences()` - 配置恢复

### 中优先级
6. 实现所有 DAO 相关的恢复方法
7. 实现加密数据解密
8. 实现 XML 解析

### 低优先级
9. 完善错误处理和日志
10. 添加单元测试

---

## 📝 总结

**restore.dart 框架已完成，核心逻辑待实现。**

- ✅ **导入完整** - 所有必要的类和 DAO 已导入
- ✅ **流程框架** - 25步恢复流程已搭建
- ⚠️ **辅助方法** - 23个方法待实现
- ⚠️ **XML 解析** - 需要添加 xml 依赖
- ⚠️ **设备 ID** - 需要获取本机设备标识

**预计工作量**: 2-3小时（实现所有辅助方法）
