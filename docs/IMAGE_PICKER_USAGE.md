# image_picker 使用指南

**版本**: `image_picker: ^1.2.1`  
**日期**: 2026-04-23  
**状态**: ✅ **已添加**

---

## 📋 功能概述

`image_picker` 是 Flutter 官方提供的图片/视频选择插件，支持：

- ✅ 从相册选择图片/视频
- ✅ 使用相机拍摄照片/录制视频
- ✅ 多选图片
- ✅ 图片压缩和尺寸调整
- ✅ 跨平台支持（iOS/Android/Web/Desktop）

---

## 🎯 核心 API

### **1. 初始化**

```dart
import 'package:image_picker/image_picker.dart';

final ImagePicker picker = ImagePicker();
```

---

### **2. 从相册选择单张图片**

```dart
Future<void> pickImageFromGallery() async {
  final XFile? image = await picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 1920,           // 可选：最大宽度
    maxHeight: 1080,          // 可选：最大高度
    imageQuality: 85,         // 可选：压缩质量 (1-100)
    preferredCameraDevice: CameraDevice.rear, // 仅用于相机
  );

  if (image != null) {
    print('图片路径: ${image.path}');
    print('图片名称: ${image.name}');
    
    // 读取图片数据
    final bytes = await image.readAsBytes();
    print('图片大小: ${bytes.length} bytes');
  } else {
    print('用户取消了选择');
  }
}
```

---

### **3. 从相机拍摄照片**

```dart
Future<void> takePhoto() async {
  final XFile? photo = await picker.pickImage(
    source: ImageSource.camera,
    preferredCameraDevice: CameraDevice.rear, // 后置摄像头
    maxWidth: 1920,
    imageQuality: 85,
  );

  if (photo != null) {
    print('照片路径: ${photo.path}');
  }
}
```

---

### **4. 多选图片**

```dart
Future<void> pickMultipleImages() async {
  final List<XFile> images = await picker.pickMultiImage(
    maxWidth: 1920,
    imageQuality: 85,
  );

  if (images.isNotEmpty) {
    print('选择了 ${images.length} 张图片');
    
    for (final image in images) {
      print('图片: ${image.name}');
    }
  }
}
```

---

### **5. 选择视频**

```dart
Future<void> pickVideo() async {
  final XFile? video = await picker.pickVideo(
    source: ImageSource.gallery,
    maxDuration: const Duration(minutes: 5), // 最长5分钟
  );

  if (video != null) {
    print('视频路径: ${video.path}');
  }
}
```

---

### **6. 录制视频**

```dart
Future<void> recordVideo() async {
  final XFile? video = await picker.pickVideo(
    source: ImageSource.camera,
    maxDuration: const Duration(minutes: 5),
  );

  if (video != null) {
    print('录制的视频: ${video.path}');
  }
}
```

---

## 📱 完整示例组件

```dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ImagePickerDemo extends StatefulWidget {
  const ImagePickerDemo({super.key});

  @override
  State<ImagePickerDemo> createState() => _ImagePickerDemoState();
}

class _ImagePickerDemoState extends State<ImagePickerDemo> {
  final ImagePicker _picker = ImagePicker();
  XFile? _selectedImage;
  List<XFile> _selectedImages = [];

  /// 从相册选择单张图片
  Future<void> _pickFromGallery() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      imageQuality: 85,
    );

    if (image != null && mounted) {
      setState(() {
        _selectedImage = image;
      });
    }
  }

  /// 从相机拍摄
  Future<void> _takePhoto() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      maxWidth: 1920,
      imageQuality: 85,
    );

    if (photo != null && mounted) {
      setState(() {
        _selectedImage = photo;
      });
    }
  }

  /// 多选图片
  Future<void> _pickMultipleImages() async {
    final List<XFile> images = await _picker.pickMultiImage(
      maxWidth: 1920,
      imageQuality: 85,
    );

    if (images.isNotEmpty && mounted) {
      setState(() {
        _selectedImages = images;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已选择 ${images.length} 张图片')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('图片选择器演示')),
      body: Column(
        children: [
          // 按钮区域
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('相册'),
                ),
                ElevatedButton.icon(
                  onPressed: _takePhoto,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('相机'),
                ),
                ElevatedButton.icon(
                  onPressed: _pickMultipleImages,
                  icon: const Icon(Icons.photo_album),
                  label: const Text('多选'),
                ),
              ],
            ),
          ),

          // 单图预览
          if (_selectedImage != null)
            Expanded(
              child: Image.file(
                File(_selectedImage!.path),
                fit: BoxFit.contain,
              ),
            ),

          // 多图预览
          if (_selectedImages.isNotEmpty)
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: _selectedImages.length,
                itemBuilder: (context, index) {
                  return Image.file(
                    File(_selectedImages[index].path),
                    fit: BoxFit.cover,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
```

---

## ⚙️ 平台配置

### **Android 配置**

在 `android/app/src/main/AndroidManifest.xml` 中添加权限：

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <!-- 相机权限 -->
    <uses-permission android:name="android.permission.CAMERA" />
    
    <!-- 存储权限（Android 12 及以下） -->
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" 
                     android:maxSdkVersion="32" />
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" 
                     android:maxSdkVersion="32" />
    
    <!-- Android 13+ 需要媒体权限 -->
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO" />
    
    <application ...>
        ...
    </application>
</manifest>
```

---

### **iOS 配置**

在 `ios/Runner/Info.plist` 中添加权限描述：

```xml
<key>NSCameraUsageDescription</key>
<string>需要访问相机以拍摄照片</string>

<key>NSPhotoLibraryUsageDescription</key>
<string>需要访问相册以选择图片</string>

<key>NSMicrophoneUsageDescription</key>
<string>需要访问麦克风以录制视频</string>
```

---

### **Web 配置**

无需额外配置，浏览器会自动处理权限请求。

---

### **Desktop (Windows/macOS/Linux)**

- ✅ Windows: 支持相册选择，不支持相机
- ✅ macOS: 支持相册选择和相机
- ✅ Linux: 支持相册选择，不支持相机

---

## 🎓 高级用法

### **1. 自定义图片质量**

```dart
// 高质量（适合上传）
final image = await picker.pickImage(
  source: ImageSource.gallery,
  imageQuality: 95,
);

// 低质量（适合缩略图）
final thumbnail = await picker.pickImage(
  source: ImageSource.gallery,
  imageQuality: 50,
  maxWidth: 400,
  maxHeight: 400,
);
```

---

### **2. 限制图片尺寸**

```dart
// 正方形头像
final avatar = await picker.pickImage(
  source: ImageSource.gallery,
  maxWidth: 200,
  maxHeight: 200,
);

// 横幅图片
final banner = await picker.pickImage(
  source: ImageSource.gallery,
  maxWidth: 1920,
  maxHeight: 400,
);
```

---

### **3. 读取图片元数据**

```dart
final image = await picker.pickImage(source: ImageSource.gallery);

if (image != null) {
  // 文件路径
  print('路径: ${image.path}');
  
  // 文件名
  print('名称: ${image.name}');
  
  // 文件大小
  final size = await image.length();
  print('大小: $size bytes');
  
  // 最后修改时间
  final modified = await image.lastModified();
  print('修改时间: $modified');
}
```

---

### **4. 错误处理**

```dart
try {
  final image = await picker.pickImage(source: ImageSource.camera);
  
  if (image == null) {
    // 用户取消了选择
    print('用户取消');
    return;
  }
  
  // 处理图片
  await processImage(image);
} catch (e) {
  // 处理错误
  print('选择图片失败: $e');
  
  if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('选择图片失败: $e')),
    );
  }
}
```

---

## 📊 与其他库的对比

| 功能 | image_picker | file_selector | file_picker |
|------|--------------|---------------|-------------|
| 相机拍摄 | ✅ | ❌ | ❌ |
| 相册选择图片 | ✅ | ❌ | ✅ |
| 相册选择视频 | ✅ | ❌ | ✅ |
| 选择文档 | ❌ | ✅ | ✅ |
| 选择目录 | ❌ | ✅ | ✅ |
| 多选图片 | ✅ | ✅ | ✅ |
| 官方维护 | ✅ | ✅ | ❌ |

---

## 🚀 最佳实践

### **1. 组合使用 file_selector 和 image_picker**

```yaml
dependencies:
  file_selector: ^1.1.0      # 文件/目录选择
  image_picker: ^1.2.1       # 相机/相册选择
```

**使用场景**:
- 选择书籍、文档 → 使用 `file_selector`
- 选择头像、封面 → 使用 `image_picker`

---

### **2. 图片压缩优化**

```dart
// 上传前压缩
final compressed = await picker.pickImage(
  source: ImageSource.gallery,
  imageQuality: 70,  // 压缩到 70%
  maxWidth: 1280,    // 限制宽度
);

// 生成缩略图
final thumbnail = await picker.pickImage(
  source: ImageSource.gallery,
  imageQuality: 50,
  maxWidth: 200,
  maxHeight: 200,
);
```

---

### **3. 权限检查**

```dart
import 'package:permission_handler/permission_handler.dart';

Future<bool> checkCameraPermission() async {
  final status = await Permission.camera.status;
  
  if (status.isDenied) {
    final result = await Permission.camera.request();
    return result.isGranted;
  }
  
  return status.isGranted;
}
```

---

## 📝 总结

### **优势**
- ✅ Flutter 官方维护，稳定可靠
- ✅ API 简洁易用
- ✅ 跨平台支持完善
- ✅ 自动处理图片压缩
- ✅ 与 file_selector 互补

### **适用场景**
- 📸 用户头像上传
- 🖼️ 书籍封面设置
- 📷 拍照记录
- 🎥 视频录制
- 📱 社交媒体分享

---

**🎉 image_picker 已成功添加到项目！🎉**
