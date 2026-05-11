# 实体类对比工具集

本目录包含用于对比 Kotlin（原 Android 项目）和 Dart（Flutter 项目）实体类的工具集。

## 📁 **文件说明**

### **1. ENTITY_COMPARISON_REPORT.md**

**完整的实体类对比报告**，记录所有实体类的对齐状态。

**内容**:
- 总体完成度统计表
- 每个实体类的详细对比（字段、方法、接口）
- 问题分类（P0/P1/P2/P3 优先级）
- 修复计划和待办事项

**维护方式**:
- 每次实现新实体类时更新
- 每周审查一次进度
- 修复问题后更新状态

---

### **2. ENTITY_COMPARISON_CHECKLIST.md**

**标准化的对比检查清单模板**，确保每次对比都系统化、全面化。

**使用场景**:
- 实现新实体类时的标准流程
- 定期审查现有实体类
- Code Review 时的检查依据

**使用步骤**:
1. 复制模板到新文件（如 `BookChapter_comparison.md`）
2. 按照检查清单逐项对比
3. 记录发现的问题和优先级
4. 更新到 `ENTITY_COMPARISON_REPORT.md`

---

### **3. compare_entities.py**

**Python 自动化对比脚本**，快速发现字段和方法的差异。

**依赖**:
```bash
pip install python>=3.6
```

**用法**:
```bash
# 基本用法
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart

# 输出到文件
python scripts/compare_entities.py \
    ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt \
    lib/data/entities/book_chapter.dart > comparison_result.md
```

**功能**:
- ✅ 自动提取 Kotlin 字段和方法
- ✅ 自动提取 Dart 字段和方法
- ✅ 对比并列出差异
- ✅ 生成 Markdown 格式报告
- ⚠️ 目前只支持基础对比，复杂逻辑需人工审查

**局限性**:
- 无法识别复杂的泛型类型
- 无法分析方法的内部逻辑
- 需要人工确认语义是否一致

---

### **4. quick_compare.sh**

**Bash 快速对比脚本**，提供即时的统计数据。

**依赖**:
- Bash shell
- grep (支持 Perl 正则)
- wc

**用法**:
```bash
# Linux/Mac
chmod +x scripts/quick_compare.sh
./scripts/quick_compare.sh BookChapter

# Windows (使用 Git Bash 或 WSL)
bash scripts/quick_compare.sh BookChapter
```

**功能**:
- ✅ 快速统计字段数量
- ✅ 列出所有字段名称
- ✅ 快速统计方法数量
- ✅ 调用 Python 脚本进行详细对比

**示例输出**:
```
======================================
实体类快速对比: BookChapter
======================================

✅ Kotlin 文件: ../legado/app/src/main/java/io/legado/app/data/entities/BookChapter.kt
✅ Dart 文件: lib/data/entities/book_chapter.dart

📊 字段统计:
--------------------------------------
Kotlin 字段数: 17
Dart 字段数:   15

📝 Kotlin 字段列表:
--------------------------------------
  var url: String
  var title: String
  var isVolume: Boolean
  ...

📊 方法统计:
--------------------------------------
Kotlin 方法数: 12
Dart 方法数:   8

🔍 运行详细对比...
--------------------------------------
[Python 脚本输出]
```

---

## 🚀 **工作流程**

### **场景 1: 实现新实体类**

1. **准备阶段**:
   ```bash
   # 找到原项目的 Kotlin 文件
   ls ../legado/app/src/main/java/io/legado/app/data/entities/
   
   # 创建 Flutter 实体类文件
   touch lib/data/entities/new_entity.dart
   ```

2. **初步对比**:
   ```bash
   # 运行快速对比
   ./scripts/quick_compare.sh NewEntity
   
   # 查看详细差异
   python scripts/compare_entities.py \
       ../legado/app/src/main/java/io/legado/app/data/entities/NewEntity.kt \
       lib/data/entities/new_entity.dart
   ```

3. **系统检查**:
   - 复制 `ENTITY_COMPARISON_CHECKLIST.md` 为 `NewEntity_checklist.md`
   - 按照清单逐项检查
   - 记录发现的问题

4. **实施修复**:
   - 按优先级修复 P0/P1 问题
   - 补充缺失的字段和方法
   - 修正类型不匹配

5. **更新文档**:
   - 在 `ENTITY_COMPARISON_REPORT.md` 中添加新实体类的对比结果
   - 更新总体完成度统计
   - 标记已完成的修复任务

---

### **场景 2: 定期审查**

**频率**: 每周一次

1. **运行所有实体的快速对比**:
   ```bash
   for entity in Book BookChapter ReplaceRule SearchBook; do
       echo "=== $entity ==="
       ./scripts/quick_compare.sh $entity
       echo ""
   done
   ```

2. **检查 P0/P1 问题的修复进度**:
   - 打开 `ENTITY_COMPARISON_REPORT.md`
   - 查看待办事项列表
   - 更新已完成的项目

3. **生成周报**:
   - 统计本周修复的问题数量
   - 记录新发现的问题
   - 规划下周的修复计划

---

### **场景 3: Code Review**

1. **开发者提交代码前**:
   - 运行快速对比脚本
   - 确保没有遗漏重要字段/方法
   - 更新对比报告

2. **审查者检查**:
   - 查看 `ENTITY_COMPARISON_REPORT.md` 中的变化
   - 确认 P0/P1 问题已修复
   - 验证类型和命名的一致性

3. **合并前最终检查**:
   - 运行完整对比脚本
   - 确认覆盖率达标（字段 ≥95%，方法 ≥90%）
   - 更新文档

---

## 📊 **质量标准**

### **字段对齐标准**

| 指标 | 要求 | 说明 |
|------|------|------|
| **覆盖率** | ≥ 95% | 允许少量可选字段缺失 |
| **类型一致性** | 100% | 必须完全一致（考虑语言差异） |
| **可空性** | 100% | `String?` vs `String` 必须准确 |
| **默认值** | ≥ 90% | 大部分默认值应一致 |

### **方法对齐标准**

| 指标 | 要求 | 说明 |
|------|------|------|
| **覆盖率** | ≥ 90% | 核心方法必须实现 |
| **签名一致性** | 100% | 参数和返回值类型必须匹配 |
| **逻辑完整性** | ≥ 95% | 核心逻辑必须一致 |
| **异常处理** | ≥ 90% | 错误处理应对齐 |

### **整体评估**

- ✅ **优秀**: 字段 ≥98%，方法 ≥95%，无 P0 问题
- ⚠️ **良好**: 字段 ≥95%，方法 ≥90%，P0 问题已修复
- ❌ **需改进**: 字段 <95% 或 方法 <90% 或 存在 P0 问题

---

## 🔧 **常见问题**

### **Q1: 为什么有些字段类型不同？**

**A**: Kotlin 和 Dart 的类型系统有差异：
- Kotlin `Long` → Dart `int`（Dart 没有 Long 类型）
- Kotlin `Boolean` → Dart `bool`
- Kotlin `List<String>` → Dart `List<String>`

只要语义等价，就认为是正确的。

---

### **Q2: 如何处理 Kotlin 的扩展函数？**

**A**: Dart 有两种选择：
1. 使用 extension（推荐）
2. 作为普通方法添加到类中

两种方式都可以，但需要在报告中注明。

---

### **Q3: 如何判断方法是"核心方法"还是"可选方法"？**

**A**: 
- **核心方法**: 被其他模块频繁调用、影响核心业务逻辑
- **可选方法**: 辅助功能、调试工具、边缘情况处理

可以通过以下方式判断：
1. 在原项目中搜索方法的引用次数
2. 查看方法是否在关键路径上
3. 咨询原项目开发者（如果有条件）

---

### **Q4: Python 脚本误报怎么办？**

**A**: 自动化脚本可能有误报，需要人工确认：
1. 检查脚本提取的字段/方法是否正确
2. 确认语义是否真的不一致
3. 如果是误报，可以在报告中标注"已确认无误"

---

### **Q5: 如何处理原项目的 TODO 注释？**

**A**: 
1. 首先确认 TODO 是否已在原项目其他地方实现
2. 如果是未实现的功能，评估是否需要迁移
3. 如果需要，在报告中列为 P2/P3 任务
4. 如果不需要，标注为" intentionally omitted"

---

## 📚 **相关资源**

- [ENTITY_COMPARISON_REPORT.md](./ENTITY_COMPARISON_REPORT.md) - 完整对比报告
- [ENTITY_COMPARISON_CHECKLIST.md](./ENTITY_COMPARISON_CHECKLIST.md) - 检查清单模板
- [COMPLETION_ANALYSIS_REPORT.md](./COMPLETION_ANALYSIS_REPORT.md) - 项目整体完成度
- [原项目 entities 目录](../../legado/app/src/main/java/io/legado/app/data/entities/)

---

## 🤝 **贡献指南**

如果你发现了新的差异或改进了对比工具：

1. 更新 `ENTITY_COMPARISON_REPORT.md`
2. 优化 `compare_entities.py` 脚本
3. 补充 `ENTITY_COMPARISON_CHECKLIST.md` 的检查项
4. 提交 Pull Request

---

**维护者**: AI Assistant  
**最后更新**: 2026-04-25  
**版本**: 1.0.0
