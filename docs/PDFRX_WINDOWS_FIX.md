# pdfrx Windows 构建问题修复指南

**日期**: 2026-04-25  
**状态**: ✅ 已解决  
**问题**: `chromium%2F7520` 路径编码导致 CMake 构建失败

---

## 🔍 问题描述

### 错误信息

```
CMake Error at flutter/ephemeral/.plugin_symlinks/pdfium_flutter/windows/CMakeLists.txt:65 (file):
  file COPY cannot find
  "C:/Users/yuyuy/Desktop/legado/legado_flutter/build/windows/x64/pdfium/chromium%2F7520/bin/pdfium.dll":
  File exists.
```

### 根本原因

1. **URL 编码问题**: `pdfium_flutter` 插件下载脚本使用了 URL 编码的路径名
   - `%2F` 是 `/` 的 URL 编码
   - 导致目录名为 `chromium%2F7520` 而非 `chromium-7520`

2. **CMake 无法识别**: CMake 期望的目录名是 `chromium-7520`，但实际存在的是 `chromium%2F7520`

3. **符号链接需求**: pdfrx 需要 Windows 开发者模式来创建符号链接

---

## ✅ 解决方案

### 前置条件

#### 1. 启用 Windows 开发者模式

```powershell
# 检查开发者模式状态
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /v AllowDevelopmentWithoutDevLicense

# 应该返回: 0x1 (已启用)
```

如果未启用：
1. 打开 **设置** → **更新和安全** → **开发者选项**
2. 开启 **开发者模式**
3. **重启计算机**

#### 2. 测试符号链接功能

```powershell
# 在项目目录测试
New-Item -ItemType SymbolicLink -Path "test_link" -Target "test_target" -ErrorAction SilentlyContinue

if ($?) {
    Write-Host "✅ 符号链接创建成功"
    Remove-Item "test_link" -Force
} else {
    Write-Host "❌ 符号链接创建失败 - 需要重启计算机"
}
```

---

### 快速修复步骤（推荐）

#### 步骤 1: 清理旧构建

```powershell
cd c:\Users\yuyuy\Desktop\legado\legado_flutter

flutter clean
Remove-Item -Recurse -Force build -ErrorAction SilentlyContinue
flutter pub get
```

#### 步骤 2: 启用 pdfrx 依赖

**pubspec.yaml**:
```yaml
dependencies:
  pdfrx: ^2.2.24  # PDF渲染（跨平台，基于PDFium）
```

**lib/models/local_book/pdf_file.dart**:
```dart
import 'package:pdfrx/pdfrx.dart';  // 取消注释
```

**lib/main.dart**:
```dart
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 配置 pdfrx 缓存目录（Windows/Linux/macOS 必需）
  final cacheDir = await getTemporaryDirectory();
  Pdfrx.getCacheDirectory = () async => cacheDir.path;
  
  runApp(const MyApp());
}
```

#### 步骤 3: 首次构建（会失败但会下载 PDFium）

```powershell
flutter build windows --debug
```

**预期结果**: 构建失败，但 PDFium 文件已下载到 `build/windows/x64/pdfium/chromium%2F7520/`

#### 步骤 4: 修复路径编码问题

```powershell
# 重命名错误的目录
Rename-Item -Path "build\windows\x64\pdfium\chromium%2F7520" -NewName "chromium-7520"
```

#### 步骤 5: 重新构建

```powershell
flutter build windows --debug
```

**预期结果**: ✅ 构建成功！

---

### 验证构建结果

```powershell
# 检查关键 DLL 文件
Get-ChildItem "build\windows\x64\runner\Debug\*.dll" | Select-Object Name, Length

# 应该看到:
# pdfium.dll                              20,020,0208 bytes ✅
# flutter_windows.dll                     5,440 bytes
# quickjs_c_bridge.dll                    7,376 bytes
# sqlite3.dll                             5,536 bytes
# ... 其他插件 DLL
```

---

## 🎯 完整构建流程

```powershell
# 1. 清理
flutter clean
Remove-Item -Recurse -Force build

# 2. 获取依赖
flutter pub get

# 3. 首次构建（会失败）
flutter build windows --debug

# 4. 修复路径
Rename-Item -Path "build\windows\x64\pdfium\chromium%2F7520" -NewName "chromium-7520"

# 5. 重新构建
flutter build windows --debug

# 6. 验证
Test-Path "build\windows\x64\runner\Debug\pdfium.dll"
# 应该返回: True
```

---

## ⚠️ 常见问题

### Q1: 仍然提示符号链接错误？

**A**: 
1. 确认开发者模式已启用
2. **重启计算机**使配置生效
3. 以**管理员身份**运行终端重试

### Q2: pdfium.dll 不存在？

**A**: 
1. 检查目录是否存在：`build/windows/x64/pdfium/`
2. 检查目录名是否为 `chromium-7520`（不是 `chromium%2F7520`）
3. 如果目录不存在，重新执行步骤 3-5

### Q3: 运行时提示 "Pdfrx.getCacheDirectory is not set"？

**A**: 确保在 `main.dart` 中添加了缓存目录配置：

```dart
final cacheDir = await getTemporaryDirectory();
Pdfrx.getCacheDirectory = () async => cacheDir.path;
```

### Q4: 如何避免每次都手动修复？

**A**: 
- 这是 `pdfium_flutter` 插件的已知问题
- 等待插件更新修复
- 或者将此修复步骤添加到 CI/CD 脚本中

---

## 📝 经验总结

### 关键教训

1. **URL 编码兼容性**: 跨平台开发时注意路径编码问题
   - Windows 文件系统不支持 `%2F` 作为路径分隔符
   - CMake 期望标准路径格式

2. **开发者模式必要性**: Windows 符号链接需要特殊权限
   - 普通用户默认无法创建符号链接
   - 必须启用开发者模式或以管理员身份运行

3. **缓存目录配置**: 非移动端平台必须手动设置
   - Android/iOS 有默认的缓存目录
   - Windows/Linux/macOS 需要显式配置

4. **快速修复方案**: 重命名目录比重试下载更高效
   - PDFium 文件大小约 50-100MB
   - 重命名只需几毫秒

### 最佳实践

1. **首次构建前检查**:
   ```powershell
   # 检查开发者模式
   reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /v AllowDevelopmentWithoutDevLicense
   
   # 测试符号链接
   New-Item -ItemType SymbolicLink -Path "test" -Target "target"
   ```

2. **构建后验证**:
   ```powershell
   # 检查关键文件
   Test-Path "build\windows\x64\runner\Debug\pdfium.dll"
   Test-Path "build\windows\x64\runner\Debug\quickjs_c_bridge.dll"
   ```

3. **自动化修复脚本**:
   ```powershell
   # fix_pdfrx_build.ps1
   if (Test-Path "build\windows\x64\pdfium\chromium%2F7520") {
       Rename-Item -Path "build\windows\x64\pdfium\chromium%2F7520" -NewName "chromium-7520"
       Write-Host "✅ pdfrx 路径已修复"
   }
   ```

---

## 📚 参考资料

- [pdfrx Package Documentation](https://pub.dev/packages/pdfrx)
- [Enable Developer Mode on Windows](https://docs.microsoft.com/en-us/windows/apps/get-started/enable-your-device-for-development)
- [PDFium Binaries](https://github.com/bblanchon/pdfium-binaries)
- [Flutter Windows Development](https://docs.flutter.dev/desktop/windows)

---

**最后更新**: 2026-04-25  
**适用版本**: pdfrx ^2.2.24, Flutter 3.41.6
