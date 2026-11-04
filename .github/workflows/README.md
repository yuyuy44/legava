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
2. Setup pnpm 9（对齐 package.json 的 engines: pnpm >=9）
3. pnpm install --no-frozen-lockfile
4. pnpm build → vue-tsc 类型检查 + vite build + scripts/sync.js
5. sync.js 自动复制 dist/* → assets/web/vue/（仅在 Actions 环境执行）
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
- `modules/web/scripts/sync.js` - 产物同步脚本，由 `pnpm build` 末尾调用。
  它内部检测 `process.env.GITHUB_ENV`，**仅在 Actions 环境复制文件**，
  因此本地 `pnpm build` 不会污染 assets（沿用原项目设计）。
- `scripts/run_tests.ps1` / `scripts/run_tests.sh` - Flutter 测试脚本

> 注：早期文档提到的 `scripts/sync_web_ui.ps1` / `.bat` 实际并不存在，已移除。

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
cd legava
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
cache: 'pnpm'
cache-dependency-path: modules/web/package.json
```

加速依赖安装，减少构建时间。

> 仓库尚未提交 `pnpm-lock.yaml`，暂以 `package.json` 作为缓存键。
> 建议在本地执行 `cd modules/web && pnpm install` 生成并提交 `pnpm-lock.yaml`，
> 然后把该路径改为 `modules/web/pnpm-lock.yaml`、安装命令恢复为
> `pnpm install --frozen-lockfile`，以获得可复现构建。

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
- **Destination**: assets/web/vue/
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
pnpm type-check   # 检查类型错误
pnpm lint:fix     # 修复代码风格
```

---

### **问题 2：同步失败**

**原因**：权限问题或路径错误

**解决**：
1. 检查 `GITHUB_TOKEN` 权限
2. 确认路径正确：`assets/web/vue/`
3. 查看工作流日志

---

### **问题 3：无限循环**

**原因**：提交的变更再次触发工作流

**解决**：
已在提交信息中添加 `[skip ci]`，GitHub 会跳过此次提交的 CI。

---

## 📊 与原项目对比

| 特性 | 原项目 (legado) | Flutter 项目 (legava) |
|------|----------------|------------------------------|
| **包管理器** | pnpm (>=9) | pnpm 9（已对齐） |
| **构建命令** | `pnpm build`（= type-check + vite build + sync.js） | `pnpm build`（已对齐） |
| **同步脚本** | `modules/web/scripts/sync.js` | 同一脚本，仅将产物路径改为 Flutter 结构 |
| **目标路径** | `app/src/main/assets/web/vue/` | `assets/web/vue/` |
| **自动提交** | ✅ (CI/CD 中) | ✅ (git-auto-commit-action) |
| **本地脚本** | ❌ | ❌（sync.js 检测到非 CI 环境会自动跳过） |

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

---

# Flutter 版本：由 pubspec 驱动

CI 里**不再写死 Flutter 版本**，而是：

```yaml
- uses: subosito/flutter-action@v2
  with:
    flutter-version-file: pubspec.yaml
    channel: stable
```

`flutter-action` 会读 `pubspec.yaml` 的 `environment.flutter`：

```yaml
environment:
  sdk: ^3.13.5
  flutter: 3.47.9   # ← 唯一版本来源
```

## 升级 Flutter 后怎么做

```bash
flutter upgrade                     # 或换 SDK
dart tool/sync_flutter_version.dart # 把 environment.flutter 同步成本地版本
git add pubspec.yaml && git commit -m "chore: 升级 Flutter 到 x.y.z"
```

- **不需要改 workflow**：`flutter-ci.yml` 与 `build-release.yml` 都从 pubspec 读。
- 只想检查是否一致（例如本地改了 SDK 但忘了同步）：

  ```bash
  dart tool/sync_flutter_version.dart --check   # 不一致时退出码 1
  ```

- `flutter pub get` 本身也会校验：本地 Flutter 版本不满足 `environment.flutter`
  会直接报错，所以「本地能跑、CI 用旧版本」这种情况不会发生。

> 为什么不用 `flutter-version: 'x.y.z'`：那样每次升级都要改 4 处 workflow
> （build-release 3 处 + flutter-ci 1 处），漏改就会出现 CI 与本地不一致。
