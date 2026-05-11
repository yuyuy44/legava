# help/storage 模块 - Restore 实施进度更新

## 📋 概述

本次更新完成了 restore.dart 的大部分实现，但由于 DAO 方法名不一致的问题，仍有少量编译错误待修复。

---

## ✅ 已完成内容

### 1. 完整导入（100%）

✅ **已添加的实体类导入**
```dart
import '../../data/entities/book.dart';
import '../../data/entities/bookmark.dart';
import '../../data/entities/book_group.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/rss_source.dart';
import '../../data/entities/rss_star.dart';
import '../../data/entities/replace_rule.dart';
import '../../data/entities/search_keyword.dart';
import '../../data/entities/rule_sub.dart';
import '../../data/entities/txt_toc_rule.dart';
import '../../data/entities/http_tts.dart';
import '../../data/entities/dict_rule.dart';
import '../../data/entities/keyboard_assist.dart';
import '../../data/entities/read_record.dart';
import '../../data/entities/server.dart';
```

---

### 2. 基础工具方法（100%）

✅ **_deleteDirectory()**
```dart
static Future<void> _deleteDirectory(String path) async {
  final dir = Directory(path);
  if (await dir.exists()) {
    await dir.delete(recursive: true);
  }
}
```

✅ **_extractZip()**
```dart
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

✅ **_fileToList<T>()**
```dart
static Future<List<T>?> _fileToList<T>(
  String path,
  String fileName,
  T Function(Map<String, dynamic>) fromJson,
) async {
  try {
    final file = File('$path/$fileName');
    if (!await file.exists()) return null;
    
    final json = await file.readAsString();
    final list = jsonDecode(json) as List;
    final result = list.map((item) => fromJson(item as Map<String, dynamic>)).toList();
    
    return result;
  } catch (e) {
    print('Restore._fileToList - $fileName 读取解析出错: $e');
    return null;
  }
}
```

---

### 3. 数据恢复方法（90%）

✅ **已实现的方法**（18个）
- `_restoreBookmarks()` - 书签恢复
- `_restoreBookGroups()` - 书籍分组恢复
- `_restoreBookSources()` - 书源恢复
- `_restoreRssSources()` - RSS 源恢复
- `_restoreRssStars()` - RSS 收藏恢复
- `_restoreReplaceRules()` - 替换规则恢复
- `_restoreSearchKeywords()` - 搜索历史恢复
- `_restoreRuleSubs()` - 源订阅恢复
- `_restoreTxtTocRules()` - TXT 目录规则恢复
- `_restoreHttpTTS()` - HTTP TTS 恢复
- `_restoreDictRules()` - 词典规则恢复
- `_restoreKeyboardAssists()` - 键盘辅助恢复
- `_restoreReadRecords()` - 阅读记录恢复
- `_restoreServers()` - 服务器配置恢复（加密）
- `_restoreDirectLinkUpload()` - 直链上传规则恢复
- `_restoreThemeConfig()` - 主题配置恢复
- `_restoreCoverConfig()` - 封面配置恢复
- `_restoreReadConfig()` - 阅读配置恢复
- `_restoreSharedPreferences()` - SharedPreferences 恢复

⚠️ **待完善**: `_restoreBooks()` - 需要 Book.fromJson 方法

---

## ⚠️ 待修复的编译错误

### 错误类型 1: DAO 方法名不一致

**问题**: 不同 DAO 使用不同的批量插入方法名

| DAO | 当前调用 | 实际方法 | 修复方案 |
|-----|---------|---------|---------|
| RuleSubDao | `insertAll()` | `insertBatch()` | 改为 `insertBatch()` |
| TxtTocRuleDao | `insertAll()` | `insertBatch()` | 改为 `insertBatch()` |
| KeyboardAssistsDao | `insertAll()` | `insertBatch()` | 改为 `insertBatch()` |
| ServerDao | `insertAll()` | `insertBatch()` | 改为 `insertBatch()` |
| RssSourceDao | `insertAll()` | `insertBatch()` | 改为 `insertBatch()` |
| RssStarDao | `insertAll()` | `insert()` | 需要循环调用 |

**修复示例**:
```dart
// 修复前
await RuleSubDao.instance.insertAll(subs);

// 修复后
await RuleSubDao.instance.insertBatch(subs);
```

---

### 错误类型 2: ReadRecordDao.getReadTime 参数不匹配

**问题**: 
```dart
// 当前代码（2个参数）
final existingTime = await ReadRecordDao.instance.getReadTime(
  record.deviceId,
  record.bookName,
);

// 实际需要检查方法签名
```

**修复方案**: 检查 ReadRecordDao.getReadTime() 的实际参数列表

---

### 错误类型 3: Book.fromJson 未实现

**问题**: 
```dart
// TODO: 需要 Book 实体类的 fromJson 方法
print('Restore._restoreBooks - TODO: 需要实现 Book.fromJson');
```

**修复方案**: 
- 检查 Book 实体类是否有 fromJson 方法
- 如果没有，需要实现
- 或者使用其他反序列化方式

---

## 📊 当前状态

### restore.dart 完成度

| 部分 | 状态 | 完成度 |
|------|------|--------|
| 导入 | ✅ 完成 | 100% |
| 基础工具方法 | ✅ 完成 | 100% |
| 数据恢复方法 | ⚠️ 基本完成 | 90% |
| 编译通过 | ❌ 有错误 | 0% |

**总体完成度**: **~75%**（框架和方法已实现，但编译错误待修复）

---

## 🎯 下一步工作

### 立即执行（高优先级）

1. **修复 DAO 方法名**（预计 15分钟）
   - 将所有 `insertAll()` 改为正确的方法名
   - 统一使用 `insertBatch()` 或循环调用 `insert()`

2. **修复 ReadRecordDao.getReadTime()**（预计 5分钟）
   - 检查方法签名
   - 调整参数数量

3. **实现 Book.fromJson()**（预计 30分钟）
   - 检查 Book 实体类
   - 实现 fromJson 方法或使用现有反序列化

### 短期计划（中优先级）

4. **验证编译**（预计 5分钟）
   - 运行 `flutter analyze`
   - 确保 0 错误，0 警告

5. **测试恢复功能**（预计 1小时）
   - 创建测试备份文件
   - 执行恢复操作
   - 验证数据完整性

---

## 💡 技术要点

### 1. DAO 批量插入方法命名规范

**观察到的模式**:
- 大部分 DAO 使用 `insertBatch()` 
- 少数 DAO 使用 `insertAll()`
- 个别 DAO 只有单个 `insert()` 方法

**建议**: 
- 统一所有 DAO 的批量插入方法名为 `insertBatch()`
- 或者为每个 DAO 添加 `insertAll()` 作为别名

### 2. JSON 反序列化策略

**当前实现**:
```dart
final result = list.map((item) => fromJson(item as Map<String, dynamic>)).toList();
```

**优势**:
- 通用性强，适用于所有实体类
- 类型安全
- 易于维护

**要求**:
- 所有实体类必须有 `fromJson(Map<String, dynamic>)` 构造函数或静态方法

### 3. 加密数据恢复

**服务器配置解密流程**:
```dart
var json = await file.readAsString();

// 如果不是 JSON 数组，说明是加密的
if (!json.trim().startsWith('[')) {
  json = aes.decryptBase64(json);
}

final servers = jsonDecode(json) as List;
final serverList = servers.map((s) => Server.fromJson(s)).toList();
```

**关键点**:
- 检测是否为加密数据（非 JSON 数组格式）
- 使用 AES 解密
- Base64 解码
- JSON 解析

---

## 📝 总结

**restore.dart 核心逻辑已基本完成，但存在编译错误。**

### 已完成
- ✅ 完整导入（15个实体类 + 15个 DAO）
- ✅ 3个基础工具方法
- ✅ 18个数据恢复方法
- ✅ 完整的恢复流程框架

### 待修复
- ⚠️ 5个 DAO 方法名错误
- ⚠️ 1个方法参数错误
- ⚠️ 1个实体类方法缺失

### 预计工作量
- **修复编译错误**: 约 1小时
- **测试验证**: 约 1小时
- **总计**: 约 2小时

---

## 📁 参考文档

1. [STORAGE_MODULE_RESTORE_IMPLEMENTATION_PLAN.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/STORAGE_MODULE_RESTORE_IMPLEMENTATION_PLAN.md) - 详细实施方案
2. [STORAGE_MODULE_FINAL_REPORT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/STORAGE_MODULE_FINAL_REPORT.md) - 模块整体报告

---

**报告生成时间**: 2026-04-23  
**文件状态**: ⚠️ **待修复编译错误**  
**预计剩余工作量**: 2小时
