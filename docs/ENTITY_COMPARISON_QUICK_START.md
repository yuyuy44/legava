# 实体类对比工具集 - 快速开始指南

## 🎯 **目标**

解决在迁移过程中反复发现实体类遗漏字段、方法、类型不一致等问题，建立系统化的对比流程。

---

## 📦 **安装和设置**

### **1. Python 依赖（可选）**

如果使用自动化对比脚本：

```bash
# 检查 Python 版本
python3 --version  # 需要 >= 3.6

# 无需额外依赖，使用标准库即可
```

### **2. Bash 环境（可选）**

如果使用快速对比脚本：

```bash
# Linux/Mac: 默认支持
# Windows: 使用 Git Bash 或 WSL

# 赋予执行权限
chmod +x scripts/quick_compare.sh
```

---

## 🚀 **快速开始**

### **场景 1: 我想对比 BookChapter 的差异**

```bash
# 方法 1: 使用快速对比脚本（推荐）
./scripts/quick_compare.sh BookChapter

# 方法 2: 使用 Python 脚本生成详细报告
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart

# 方法 3: 查看已有的对比报告
cat docs/ENTITY_COMPARISON_REPORT.md | grep -A 50 "BookChapter"
```

---

### **场景 2: 我要实现一个新的实体类**

**步骤**:

1. **找到原项目的 Kotlin 文件**:
   ```bash
   ls ../legado/app/src/main/java/io/legado/app/data/entities/
   ```

2. **创建 Flutter 的 Dart 文件**:
   ```bash
   touch lib/data/entities/new_entity.dart
   ```

3. **运行快速对比**:
   ```bash
   ./scripts/quick_compare.sh NewEntity
   ```

4. **使用检查清单逐项对比**:
   - 复制 `docs/ENTITY_COMPARISON_CHECKLIST.md`
   - 按照清单完成所有检查项
   - 记录发现的问题

5. **实施修复**:
   - 优先修复 P0 问题（影响核心功能）
   - 然后修复 P1/P2 问题
   - 最后处理 P3 问题（可选）

6. **更新文档**:
   - 在 `docs/ENTITY_COMPARISON_REPORT.md` 中添加新实体的对比结果
   - 更新总体完成度统计

---

### **场景 3: 我想查看所有实体类的完成度**

```bash
# 查看完整报告
cat docs/ENTITY_COMPARISON_REPORT.md | head -50

# 或者直接在编辑器中打开
code docs/ENTITY_COMPARISON_REPORT.md
```

**重点关注**:
- 总体完成度表格
- 标记为 ❌ 的实体类
- P0 优先级的问题列表

---

## 📊 **常用命令速查**

### **对比单个实体**

```bash
# 快速统计
./scripts/quick_compare.sh BookChapter

# 详细对比
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart > BookChapter_comparison.md
```

### **批量对比所有实体**

```bash
# Linux/Mac
for entity in Book BookChapter ReplaceRule SearchBook; do
    echo "=== $entity ==="
    ./scripts/quick_compare.sh $entity
    echo ""
done

# Windows PowerShell
$entities = @("Book", "BookChapter", "ReplaceRule", "SearchBook")
foreach ($entity in $entities) {
    Write-Host "=== $entity ==="
    bash scripts/quick_compare.sh $entity
    Write-Host ""
}
```

### **查找缺失的字段**

```bash
# 使用 Python 脚本
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart | grep "❌ Dart 中缺失的字段" -A 10
```

### **检查类型不匹配**

```bash
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart | grep "⚠️ 类型不匹配" -A 10
```

---

## 🔍 **解读对比结果**

### **字段对比示例**

```markdown
### ❌ Dart 中缺失的字段

| 字段名 | Kotlin 类型 |
|--------|------------|
| `isVip` | `Boolean` |
| `isPay` | `Boolean` |

### ⚠️ 类型不匹配的字段

| 字段名 | Kotlin 类型 | Dart 类型 |
|--------|------------|----------|
| `start` | `Long?` | `int` |
```

**解读**:
- ❌ 表示完全缺失，需要添加
- ⚠️ 表示类型有差异，需要确认是否等价
  - `Long?` vs `int`: Dart 没有 Long，用 int 代替是可以的
  - 但可空性不同（`Long?` vs `int`），应该改为 `int?`

---

### **方法对比示例**

```markdown
### ❌ Dart 中缺失的方法

- `putBigVariable()`
- `getBigVariable()`
- `primaryStr()`
```

**解读**:
- 列出所有缺失的方法
- 需要根据优先级决定是否需要实现
- P0/P1 方法必须实现，P3 方法可以暂缓

---

## 📝 **维护对比报告**

### **何时更新**

1. **实现新实体类时**: 立即添加对比结果
2. **修复问题时**: 更新状态和完成度
3. **每周审查时**: 更新进度和待办事项
4. **Code Review 时**: 确认覆盖率达标

### **如何更新**

1. 打开 `docs/ENTITY_COMPARISON_REPORT.md`
2. 找到对应实体类的章节
3. 更新字段和方法的对比表格
4. 调整完成度百分比
5. 更新待办事项列表
6. 提交更改

---

## 🎓 **最佳实践**

### **1. 先对比，再实现**

不要凭记忆或猜测实现实体类，始终先运行对比脚本，确保了解所有字段和方法。

### **2. 按优先级修复**

- **P0**: 立即修复（影响核心功能）
- **P1**: 本周内修复（影响用户体验）
- **P2**: 本月内修复（功能不完整）
- **P3**: 有空时修复（可选功能）

### **3. 保持文档同步**

每次修改代码后，立即更新对比报告，避免遗忘。

### **4. 定期审查**

每周花 30 分钟审查所有实体类的完成度，确保没有遗漏重要问题。

### **5. 团队协作**

- 在 PR 中包含对比报告的变化
- Code Review 时检查覆盖率
- 分享发现的常见问题和解决方案

---

## ❓ **常见问题**

### **Q: 为什么有些字段类型不同？**

**A**: Kotlin 和 Dart 的类型系统有差异：
- `Long` → `int`（Dart 没有 Long）
- `Boolean` → `bool`
- `List<String>` → `List<String>`

只要语义等价，就认为是正确的。

---

### **Q: 如何处理扩展函数？**

**A**: Dart 有两种选择：
1. 使用 `extension`（推荐）
2. 作为普通方法添加到类中

两种方式都可以，但需要在报告中标注。

---

### **Q: Python 脚本误报怎么办？**

**A**: 自动化脚本可能有误报，需要人工确认：
1. 检查脚本提取的字段/方法是否正确
2. 确认语义是否真的不一致
3. 如果是误报，在报告中标注"已确认无误"

---

### **Q: 如何判断方法是"核心方法"？**

**A**: 
- **核心方法**: 被其他模块频繁调用、影响核心业务逻辑
- **可选方法**: 辅助功能、调试工具、边缘情况处理

可以通过以下方式判断：
1. 在原项目中搜索方法的引用次数
2. 查看方法是否在关键路径上
3. 咨询原项目开发者（如果有条件）

---

## 📚 **相关资源**

- [ENTITY_COMPARISON_REPORT.md](./ENTITY_COMPARISON_REPORT.md) - 完整对比报告
- [ENTITY_COMPARISON_CHECKLIST.md](./ENTITY_COMPARISON_CHECKLIST.md) - 检查清单模板
- [ENTITY_COMPARISON_TOOLS_README.md](./ENTITY_COMPARISON_TOOLS_README.md) - 工具集详细说明
- [COMPLETION_ANALYSIS_REPORT.md](./COMPLETION_ANALYSIS_REPORT.md) - 项目整体完成度

---

## 🤝 **贡献**

如果你发现了新的差异或改进了对比工具：

1. 更新 `ENTITY_COMPARISON_REPORT.md`
2. 优化 `compare_entities.py` 脚本
3. 补充 `ENTITY_COMPARISON_CHECKLIST.md` 的检查项
4. 提交 Pull Request

---

**最后更新**: 2026-04-25  
**版本**: 1.0.0  
**维护者**: AI Assistant
