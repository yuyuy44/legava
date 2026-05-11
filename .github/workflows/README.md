# GitHub Actions Web UI 自动同步

## 📋 概述

此工作流自动将 Web UI 构建产物同步到 Flutter 项目的 assets 目录。

---

## 🎯 触发条件

### **1. 自动触发**
当 `modules/web/` 目录有变更并推送到 `main` 或 `master` 分支时：

```bash
git push origin main  # 如果修改了 modules/web/ 下的文件
```

### **2. 手动触发**
在 GitHub Actions 页面手动运行工作流。

---

## 🔄 工作流程

```
开发者修改 modules/web/src/ 
    ↓
git push
    ↓
GitHub Actions 触发
    ↓
1. Checkout 代码
2. Setup Node.js 20
3. npm ci (安装依赖)
4. npm run build-only (构建 Web UI)
5. 复制 dist/* → legado_flutter/assets/web/vue/
6. 验证同步结果
7. 自动提交并推送
    ↓
完成 ✅
```

---

## 📁 文件说明

### **工作流文件**
- `.github/workflows/sync_web_ui.yml` - GitHub Actions 配置

### **相关脚本**
- `scripts/sync_web_ui.ps1` - 本地手动同步脚本（PowerShell）
- `scripts/sync_web_ui.bat` - 本地手动同步脚本（Windows Batch，可选）

---

## 💡 使用场景

### **场景 1：修改 Web UI 源码**

```bash
# 1. 修改 Web UI
cd modules/web
# 编辑 src/ 下的文件...

# 2. 提交并推送
git add .
git commit -m "feat: update web UI"
git push

# 3. GitHub Actions 自动执行
#    - 构建 Web UI
#    - 同步到 Flutter assets
#    - 自动提交
```

---

### **场景 2：本地测试同步**

```powershell
# 在推送到 GitHub 之前，先在本地测试
cd legado_flutter
.\scripts\sync_web_ui.ps1
```

---

### **场景 3：手动触发工作流**

1. 进入 GitHub 仓库的 **Actions** 标签
2. 选择 **Sync Web UI to Flutter**
3. 点击 **Run workflow**
4. 选择分支（通常是 `main`）
5. 点击 **Run workflow** 按钮

---

## ⚙️ 配置说明

### **监听路径**
```yaml
on:
  push:
    paths:
      - 'modules/web/**'  # 只监听 Web UI 源码
```

**优势**：
- ✅ 其他文件变更不会触发
- ✅ 节省 CI/CD 资源
- ✅ 快速响应 Web UI 更新

---

### **Node.js 版本**
```yaml
node-version: '20'
```

与原项目保持一致（见 `modules/web/package.json` 的 `engines` 字段）。

---

### **缓存优化**
```yaml
cache: 'npm'
cache-dependency-path: modules/web/package-lock.json
```

加速依赖安装，减少构建时间。

---

### **自动提交**
```yaml
commit_message: "chore: sync Web UI to Flutter assets [skip ci]"
```

- `[skip ci]` 防止无限循环
- 清晰的提交信息
- 自动设置提交者信息

---

## 🔍 验证同步

工作流完成后，可以在 Summary 中看到：

```markdown
## Web UI Sync Summary

- **Source**: modules/web/dist/
- **Destination**: legado_flutter/assets/web/vue/
- **Status**: success

✅ Web UI successfully synced to Flutter project
```

---

## 🐛 故障排查

### **问题 1：构建失败**

**原因**：Web UI 源码有错误

**解决**：
```bash
cd modules/web
npm run type-check  # 检查类型错误
npm run lint:fix    # 修复代码风格
```

---

### **问题 2：同步失败**

**原因**：权限问题或路径错误

**解决**：
1. 检查 `GITHUB_TOKEN` 权限
2. 确认路径正确：`legado_flutter/assets/web/vue/`
3. 查看工作流日志

---

### **问题 3：无限循环**

**原因**：提交的变更再次触发工作流

**解决**：
已在提交信息中添加 `[skip ci]`，GitHub 会跳过此次提交的 CI。

---

## 📊 与原项目对比

| 特性 | 原项目 (legado) | Flutter 项目 (legado_flutter) |
|------|----------------|------------------------------|
| **触发方式** | `npm run build` | GitHub Actions |
| **同步脚本** | `scripts/sync.js` | `.github/workflows/sync_web_ui.yml` |
| **目标路径** | `app/src/main/assets/web/vue/` | `legado_flutter/assets/web/vue/` |
| **自动提交** | ✅ (CI/CD 中) | ✅ (git-auto-commit-action) |
| **本地脚本** | ❌ | ✅ (`scripts/sync_web_ui.ps1`) |

---

## 🎉 总结

**优势**：
- ✅ 完全自动化，无需手动操作
- ✅ 遵循原项目的构建逻辑
- ✅ 独立的 Flutter 项目配置
- ✅ 提供本地脚本用于测试
- ✅ 清晰的日志和错误提示

**下一步**：
1. 将 Flutter 项目推送到 GitHub
2. 启用 GitHub Actions
3. 修改 Web UI 并推送，测试自动同步
