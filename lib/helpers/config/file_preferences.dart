import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// 基于 JSON 文件的 SharedPreferences 实现（仅供桌面平台使用）
///
/// 背景：`shared_preferences` 插件在 Windows 上把数据写到
/// `%APPDATA%\<包名>\`，路径**只由包名决定、与可执行文件位置无关**。
/// 因此调试版与发布版（哪怕 exe 在不同目录）会共享同一份配置，
/// 与本项目「桌面端数据随程序走」的便携化设计冲突。
///
/// 本类实现与 [SharedPreferences] 相同的接口，但把数据写在
/// **可执行文件所在目录**下的 `config/prefs.json`，从而让配置、
/// 数据库（`data/db`）、书籍（`book`）统一随程序目录走。
///
/// 说明：只为兼容现有调用方（AppConfig 等）而实现相同接口，
/// 不追求与插件行为完全一致（例如不做跨进程同步）。
class FilePreferences implements SharedPreferences {
  FilePreferences._(this._file, Map<String, Object?> initial)
      : _data = Map<String, Object?>.of(initial);

  final File _file;
  final Map<String, Object?> _data;

  /// 单例：多个配置类（AppConfig / SourceConfig / LocalConfig）都写同一个
  /// prefs.json。若各自持有独立实例，它们的内存副本互不感知，
  /// 后写入者会覆盖前者的修改，因此必须共用同一实例。
  static FilePreferences? _instance;

  /// 当前环境是否应使用文件型实现
  ///
  /// 桌面平台才需要（移动端沿用插件）。此外 **测试环境必须排除**：
  /// 单元测试通过 `SharedPreferences.setMockInitialValues` 注入初始配置，
  /// 该 mock 只对插件实现生效；若这里返回文件实现，mock 不生效，
  /// 依赖预置配置项的测试会全部失败。
  static bool get shouldUse {
    if (!(Platform.isWindows || Platform.isMacOS)) return false;
    return Platform.environment['FLUTTER_TEST'] != 'true';
  }

  /// 创建实例（读取已存在的 JSON，不存在则为空）
  static Future<FilePreferences> create() async {
    if (_instance != null) return _instance!;

    final exeDir = p.dirname(Platform.resolvedExecutable);
    final dir = Directory(p.join(exeDir, 'config'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File(p.join(dir.path, 'prefs.json'));

    Map<String, Object?> initial = <String, Object?>{};
    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          final decoded = jsonDecode(content);
          if (decoded is Map) {
            initial = Map<String, Object?>.from(decoded);
          }
        }
      } catch (e) {
        // 文件损坏：按空配置启动，避免因解析失败导致应用无法打开
        debugPrint('FilePreferences: 读取 ${file.path} 失败，按空配置启动: $e');
      }
    }

    _instance = FilePreferences._(file, initial);
    return _instance!;
  }

  /// 落盘（写入失败不抛出，避免配置写入异常影响主流程）
  Future<void> _flush() async {
    try {
      final content = const JsonEncoder().convert(_data);
      await _file.writeAsString(content);
    } catch (e) {
      debugPrint('FilePreferences: 写入 ${_file.path} 失败: $e');
    }
  }

  @override
  Set<String> getKeys() => _data.keys.toSet();

  @override
  bool containsKey(String key) => _data.containsKey(key);

  @override
  Object? get(String key) => _data[key];

  @override
  bool? getBool(String key) => _read<bool>(key);

  @override
  int? getInt(String key) => _read<int>(key);

  @override
  String? getString(String key) => _read<String>(key);

  @override
  List<String>? getStringList(String key) {
    final value = _data[key];
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    return null;
  }

  @override
  double? getDouble(String key) {
    final value = _data[key];
    if (value is double) return value;
    // JSON 中 1 与 1.0 都会被解析成 num，而 int 不实现 double，
    // 故此处显式转换，避免读写 double 配置时返回 null。
    if (value is int) return value.toDouble();
    return null;
  }

  /// 读取并做类型校验（类型不符时返回 null，与插件行为一致）
  T? _read<T>(String key) {
    final value = _data[key];
    return value is T ? value : null;
  }

  @override
  Future<bool> setBool(String key, bool value) => _write(key, value);

  @override
  Future<bool> setInt(String key, int value) => _write(key, value);

  @override
  Future<bool> setDouble(String key, double value) => _write(key, value);

  @override
  Future<bool> setString(String key, String value) => _write(key, value);

  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _write(key, value);

  Future<bool> _write(String key, Object? value) async {
    _data[key] = value;
    await _flush();
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _data.remove(key);
    await _flush();
    return true;
  }

  @override
  Future<bool> clear() async {
    _data.clear();
    await _flush();
    return true;
  }

  /// 兼容旧接口：本实现每次 set 已立即落盘，故此处无需额外动作
  @override
  Future<bool> commit() async => true;

  @override
  Future<void> reload() async {
    // 单进程内数据始终以内存为准；此处重新读取磁盘，
    // 以便感知外部修改（插件的语义）。
    if (!await _file.exists()) return;
    try {
      final content = await _file.readAsString();
      if (content.trim().isEmpty) return;
      final decoded = jsonDecode(content);
      if (decoded is Map) {
        _data
          ..clear()
          ..addAll(Map<String, Object?>.from(decoded));
      }
    } catch (e) {
      debugPrint('FilePreferences: reload 失败: $e');
    }
  }

  /// 测试/调试用：当前数据快照
  Map<String, Object?> snapshot() => Map<String, Object?>.unmodifiable(_data);
}
