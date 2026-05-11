# MOBI模块完善计划

**创建时间**: 2026-04-27  
**目标**: 完善MOBI模块的TODO事项，提升功能完成度

---

## 📋 当前TODO清单

### 高优先级（P0）

1. ⏳ **HuffcdicDecompressor.fromMobiBook()** 
   - 位置: `decompress/huffcdic_decompressor.dart:61-68`
   - 问题: 需要MobiBook支持来读取HUFF/CDIC记录
   - 解决方案: 修改为接收PDBFile和偏移量参数

2. ⏳ **KF6Book.getText()**
   - 位置: `kf6_book.dart:53-57`
   - 问题: 需要遍历记录并解压
   - 解决方案: 实现基础文本提取逻辑

3. ⏳ **KF8Book.getText()**
   - 位置: `kf8_book.dart:70-75`
   - 问题: 需要解析SKEL/FRAG并提取HTML
   - 解决方案: 实现基础HTML文本提取

### 中优先级（P1）

4. ⏳ **KF6Book.getTableOfContents()**
   - 位置: `kf6_book.dart:62-63`
   - 问题: 需要解析TOC索引
   - 解决方案: 返回空列表或基础实现

5. ⏳ **KF8Book.getTableOfContents()**
   - 位置: `kf8_book.dart:80-81`
   - 问题: 需要解析NCX文件
   - 解决方案: 实现基础NCX解析

6. ⏳ **KF8Book._parseSections()**
   - 位置: `kf8_book.dart:56-65`
   - 问题: 需要解析SKEL和FRAG索引
   - 解决方案: 实现基础章节解析框架

### 低优先级（P2）

7. ⏳ **MobiReader异常处理**
   - 位置: `mobi_reader.dart:76`
   - 问题: 需要完善边界情况处理
   - 解决方案: 添加try-catch和验证

---

## 🎯 实施策略

### 阶段1: 修复HuffcdicDecompressor依赖（预计1小时）

**目标**: 消除循环依赖，使HuffcdicDecompressor可以独立使用

**方案**:
- 修改`fromMobiBook()`为`fromPdbFile()`
- 接收PDBFile和MobiHeader参数
- 直接读取HUFF和CDIC记录

**影响文件**:
- `decompress/huffcdic_decompressor.dart`

---

### 阶段2: 实现基础文本提取（预计2小时）

**目标**: 为KF6Book和KF8Book提供可用的getText()方法

**KF6Book.getText()实现**:
```dart
String getText() {
  final texts = <String>[];
  final palmdoc = headers.palmdoc;
  
  // 遍历所有文本记录
  for (var i = 1; i <= palmdoc.numTextRecords; i++) {
    final record = getRecord(i);
    final decompressed = decompressor.decompress(record);
    final text = utf8.decode(decompressed, allowMalformed: true);
    texts.add(text);
  }
  
  return texts.join('\n');
}
```

**KF8Book.getText()实现**:
```dart
String getText() {
  // TODO: 完整实现需要解析SKEL/FRAG
  // 当前返回简化版本
  final texts = <String>[];
  final palmdoc = headers.palmdoc;
  
  for (var i = 1; i <= palmdoc.numTextRecords; i++) {
    final record = getRecord(i);
    final decompressed = decompressor.decompress(record);
    final html = utf8.decode(decompressed, allowMalformed: true);
    // 简单去除HTML标签
    final text = html.replaceAll(RegExp(r'<[^>]*>'), '');
    texts.add(text);
  }
  
  return texts.join('\n');
}
```

**影响文件**:
- `kf6_book.dart`
- `kf8_book.dart`

---

### 阶段3: 实现基础目录解析（预计1.5小时）

**目标**: 为KF6Book和KF8Book提供基础的TOC功能

**方案**:
- KF6Book: 返回空列表（旧格式可能无TOC）
- KF8Book: 尝试解析NCX记录

**影响文件**:
- `kf6_book.dart`
- `kf8_book.dart`

---

### 阶段4: 完善异常处理（预计0.5小时）

**目标**: 添加边界检查和错误处理

**方案**:
- 在MobiReader中添加try-catch
- 验证头部魔数
- 检查记录索引范围

**影响文件**:
- `mobi_reader.dart`

---

## 📊 预期成果

| 指标 | 当前 | 完善后 |
|------|------|--------|
| TODO数量 | 22个 | 5-8个 |
| UnimplementedError | 6个 | 2-3个 |
| 功能完成度 | 95% | 98% |
| 可运行性 | ✅ | ✅✅ |

---

## ⚠️ 注意事项

1. **不追求完美**: 基础实现即可，复杂逻辑标记TODO
2. **保持对齐**: 所有实现必须与原项目逻辑一致
3. **文档更新**: 每个完善都要更新文档
4. **跨平台**: 确保iOS/Android/Windows兼容

---

**创建日期**: 2026-04-27  
**预计完成**: 2026-04-27（当天完成）  
**当前状态**: 🟡 待开始
