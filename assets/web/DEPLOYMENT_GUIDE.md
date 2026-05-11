# Web UI 部署说明（正确做法）

## 📋 概述

本文档说明 Flutter 项目如何正确获取 Web UI 文件，**无需重新构建**。

---

## ✅ 正确做法：直接复制原项目的构建产物

### **核心原则**

> **Flutter 项目不应该重新构建 Web UI，而是直接复用原项目已构建的文件。**

---

## 🎯 实施步骤

### **步骤 1：确认原项目已有构建产物**

```bash
# 检查原项目是否已有构建好的文件
Test-Path "c:\Users\yuyuy\Desktop\legado\legado\app\src\main\assets\web\vue\index.html"
# 输出: True ✅
```

---

### **步骤 2：直接复制到 Flutter assets**

```powershell
# 从原项目已构建的 assets 复制（无需 npm build）
Copy-Item -Path "c:\Users\yuyuy\Desktop\legado\legado\app\src\main\assets\web\vue" `
          -Destination "c:\Users\yuyuy\Desktop\legado\legado_flutter\assets\web\" `
          -Recurse -Force
```

**耗时**: < 1 秒（vs 重新构建需要 ~60 秒）

---

### **步骤 3：重新构建 Flutter**

```bash
cd c:\Users\yuyuy\Desktop\legado\legado_flutter
flutter pub get
flutter build [platform]
```

---

## ❌ 错误做法：在 modules/web 重新构建

### **为什么不要这样做？**

```bash
# ❌ 错误：在 modules/web 构建
cd legado/modules/web
npm install      # 安装 342 个依赖包（耗时 ~50 秒）
npm run build    # 构建 1633 个模块（耗时 ~9 秒）

# 然后复制到 Flutter
cp dist/* ../../legado_flutter/assets/web/vue/
```

**问题**：
1. ❌ **浪费时间**：每次都要重新构建（~60 秒）
2. ❌ **依赖混乱**：Flutter 项目依赖 Node.js 环境
3. ❌ **职责不清**：Flutter 不应该管理 Web UI 的构建
4. ❌ **可能不一致**：如果源码被修改，可能与原项目不同步
5. ❌ **耦合过紧**：Flutter 项目与 modules/web 绑定

---

## 📊 对比表

| 特性 | 正确做法（复制） | 错误做法（重新构建） |
|------|----------------|-------------------|
| **耗时** | < 1 秒 | ~60 秒 |
| **需要 Node.js** | ❌ 不需要 | ✅ 需要 |
| **需要 npm install** | ❌ 不需要 | ✅ 需要（342 个包） |
| **需要构建** | ❌ 不需要 | ✅ 需要（1633 个模块） |
| **文件一致性** | ✅ 与原项目完全一致 | ⚠️ 可能不一致 |
| **职责清晰** | ✅ Flutter 只负责复制 | ❌ Flutter 管理构建 |
| **解耦合** | ✅ 不依赖 modules/web | ❌ 强耦合 |
| **适用场景** | ✅ 所有场景 | ❌ 仅开发 Web UI 时 |

---

## 🔄 何时需要重新构建？

### **场景 1：修改了 Web UI 源码**

```bash
# 1. 修改 modules/web/src/ 下的文件
cd legado/modules/web
# 编辑 Vue 组件...

# 2. 重新构建（只在原项目目录）
npm run build

# 3. sync.js 会自动复制到 app/src/main/assets/web/vue/
#    （如果在 GitHub Actions 环境）

# 4. 手动复制（本地开发）
cp -r dist/* ../app/src/main/assets/web/vue/

# 5. Flutter 项目再从原项目 assets 复制
cp -r ../app/src/main/assets/web/vue ../../legado_flutter/assets/web/
```

---

### **场景 2：原项目更新了 Web UI**

```bash
# 1. 拉取最新代码
git pull

# 2. 检查 app/src/main/assets/web/vue/ 是否更新
git diff HEAD~1 -- app/src/main/assets/web/vue/

# 3. 如果有更新，复制到 Flutter
cp -r legado/app/src/main/assets/web/vue legado_flutter/assets/web/

# 4. 重新构建 Flutter
cd legado_flutter
flutter pub get
```

---

### **场景 3：首次设置 Flutter 项目**

```bash
# 直接从原项目复制（无需构建）
cp -r legado/app/src/main/assets/web/vue legado_flutter/assets/web/

# 构建 Flutter
cd legado_flutter
flutter pub get
```

---

## 💡 自动化脚本推荐

### **PowerShell 脚本（deploy_web.ps1）**

```powershell
# deploy_web.ps1 - 从原项目复制 Web UI 到 Flutter

$SourcePath = "c:\Users\yuyuy\Desktop\legado\legado\app\src\main\assets\web\vue"
$DestPath = "c:\Users\yuyuy\Desktop\legado\legado_flutter\assets\web"

Write-Host "Checking source path..." -ForegroundColor Cyan
if (-not (Test-Path $SourcePath)) {
    Write-Host "❌ Source path not found: $SourcePath" -ForegroundColor Red
    exit 1
}

Write-Host "Copying Web UI from original project..." -ForegroundColor Green
Copy-Item -Path $SourcePath -Destination $DestPath -Recurse -Force

Write-Host "✅ Copy complete!" -ForegroundColor Green
Write-Host "Next step: cd legado_flutter && flutter pub get" -ForegroundColor Yellow
```

**使用方法**：
```powershell
.\deploy_web.ps1
```

---

### **Batch 脚本（deploy_web.bat）**

```batch
@echo off
set SOURCE=c:\Users\yuyuy\Desktop\legado\legado\app\src\main\assets\web\vue
set DEST=c:\Users\yuyuy\Desktop\legado\legado_flutter\assets\web

echo Checking source path...
if not exist %SOURCE% (
    echo ❌ Source path not found: %SOURCE%
    exit /b 1
)

echo Copying Web UI from original project...
xcopy /E /Y %SOURCE%\* %DEST%\vue\

echo ✅ Copy complete!
echo Next step: cd legado_flutter ^&^& flutter pub get
pause
```

---

## 📝 常见问题

### **Q1: 如果原项目没有构建产物怎么办？**

**A**: 这种情况很少见，因为原项目的 Git 仓库通常包含已构建的文件。如果真的没有：

```bash
# 只在原项目目录构建一次
cd legado/modules/web
npm install
npm run build

# 构建产物会自动保存到 app/src/main/assets/web/vue/
# 之后 Flutter 就可以直接复制了
```

---

### **Q2: 如何确保文件一致性？**

**A**: 使用文件对比工具验证：

```powershell
# 对比原项目和 Flutter 项目的文件
Compare-Object `
  (Get-ChildItem "legado/app/src/main/assets/web/vue" -Recurse | Select-Object Name, Length) `
  (Get-ChildItem "legado_flutter/assets/web/vue" -Recurse | Select-Object Name, Length)

# 如果没有输出，说明完全一致 ✅
```

---

### **Q3: 为什么要保持与原项目一致？**

**A**: 
1. **功能对齐**：确保 Flutter 项目与原项目功能完全一致
2. **便于维护**：原项目更新时，只需简单复制
3. **减少错误**：避免重新构建引入的差异
4. **节省时间**：无需每次重新构建

---

## 🎉 总结

**核心原则**：
- ✅ **Flutter 项目只负责复制，不负责构建**
- ✅ **直接从原项目已构建的 assets 复制**
- ✅ **保证与原项目 100% 一致**
- ✅ **节省时间，简化流程**

**正确流程**：
```bash
# 1. 从原项目复制（< 1 秒）
cp legado/app/src/main/assets/web/vue legado_flutter/assets/web/

# 2. 构建 Flutter
cd legado_flutter && flutter pub get
```

**错误流程**：
```bash
# ❌ 不要这样做！
cd legado/modules/web && npm install && npm run build
cp dist/* legado_flutter/assets/web/vue/
```

**记住**：Flutter 项目是**消费者**，不是**生产者**！🎯
