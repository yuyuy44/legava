/// 应用辞典协议（对应上游 ColorDictProtocol.kt）
///
/// 上游通过 Android Intent action `colordict.intent.action.SEARCH` /
/// `goldendict.intent.action.SEARCH` 调用 ColorDict / GoldenDict 系外部辞典。
/// 本端采用跨平台等价的自定义 URL scheme（两款应用均支持），
/// 借助 url_launcher 在 iOS / Windows / Android 上统一调用；
/// Android 侧在 AndroidManifest 的 `<queries>` 中声明对应 scheme 保证可见性。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/app_i18n.dart';

enum ExternalDictApp { auto, colorDict, goldenDict }

class ColorDictProtocol {
  ColorDictProtocol._();

  static const String colorDictScheme = 'colordict';
  static const String goldenDictScheme = 'goldendict';

  /// 各辞典的查询 URL（scheme Uri 传参，避免手写 encode）
  static Uri? uriFor(ExternalDictApp app, String query) {
    if (query.trim().isEmpty) return null;
    switch (app) {
      case ExternalDictApp.colorDict:
        return Uri(
          scheme: colorDictScheme,
          host: 'search',
          queryParameters: {'q': query},
        );
      case ExternalDictApp.goldenDict:
        return Uri(
          scheme: goldenDictScheme,
          host: 'lookup',
          queryParameters: {'word': query},
        );
      case ExternalDictApp.auto:
        return null;
    }
  }

  /// 按配置解析具体应用（'' 或 'auto' 表示自动选第一个可用）
  static ExternalDictApp appFromSetting(String value) {
    return switch (value) {
      'colordict' => ExternalDictApp.colorDict,
      'goldendict' => ExternalDictApp.goldenDict,
      _ => ExternalDictApp.auto,
    };
  }

  static String settingFor(ExternalDictApp app) => switch (app) {
    ExternalDictApp.colorDict => 'colordict',
    ExternalDictApp.goldenDict => 'goldendict',
    ExternalDictApp.auto => '',
  };

  /// 探测当前设备上可用的外部辞典应用，按 [preferred] 优先排序
  static Future<List<ExternalDictApp>> availableApps({
    String preferred = '',
  }) async {
    final order = <ExternalDictApp>[];
    final preset = appFromSetting(preferred);
    if (preset != ExternalDictApp.auto) order.add(preset);
    for (final app in [ExternalDictApp.colorDict, ExternalDictApp.goldenDict]) {
      if (!order.contains(app)) order.add(app);
    }
    final result = <ExternalDictApp>[];
    for (final app in order) {
      final uri = uriFor(app, '__probe__');
      if (uri == null) continue;
      try {
        if (await canLaunchUrl(uri)) result.add(app);
      } catch (_) {
        // 平台不支持该 scheme 时跳过
      }
    }
    return result;
  }

  /// 启动外部辞典查询；返回是否成功唤起了应用
  static Future<bool> launch(String query, {String preferred = ''}) async {
    final apps = await availableApps(preferred: preferred);
    for (final app in apps) {
      final uri = uriFor(app, query);
      if (uri == null) continue;
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (_) {
        // 尝试下一个可用辞典
      }
    }
    return false;
  }

  static String labelOf(ExternalDictApp app) => switch (app) {
    ExternalDictApp.colorDict => 'ColorDict',
    ExternalDictApp.goldenDict => 'GoldenDict',
    ExternalDictApp.auto => AppI18n.t('external_dict_auto_default'),
  };
}

/// 弹出外部辞典选择框（对应上游 ExternalDictDialog.kt）
Future<void> showExternalDictDialog(
  BuildContext context,
  String query, {
  String preferred = '',
}) async {
  final apps = await ColorDictProtocol.availableApps(preferred: preferred);
  if (!context.mounted) return;
  if (apps.isEmpty) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppI18n.t('external_dict_empty'))));
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppI18n.t('external_dict')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final app in apps)
            ListTile(
              title: Text(ColorDictProtocol.labelOf(app)),
              onTap: () {
                Navigator.of(ctx).pop();
                unawaited(
                  ColorDictProtocol.launch(
                    query,
                    preferred: ColorDictProtocol.settingFor(app),
                  ),
                );
              },
            ),
        ],
      ),
    ),
  );
}
