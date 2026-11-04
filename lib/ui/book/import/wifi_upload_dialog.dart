/// WiFi 传书入口 - 对应原项目 Web 服务里的「WiFi 传书」页
///
/// 手机与电脑同一局域网时，用电脑浏览器打开 `http://<手机IP>:<端口>/uploadBook/`
/// 把本地书籍上传到手机（表单 POST 到 `/addLocalBook`）。
/// 应用内此前只有本地文件选择入口，这里补上"用电脑传书"的入口与地址展示。
library;

import 'dart:async';
import 'dart:io'; // Platform

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/services/web_service.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/network_utils.dart';

/// 传书页相对路径（Web 服务静态目录下的 uploadBook）
const String wifiUploadPath = '/uploadBook/';

/// 展示 WiFi 传书对话框
///
/// - Web 服务未开启时先提示并允许一键开启；
/// - 展示所有可用的局域网地址，支持复制与直接在浏览器打开。
Future<void> showWifiUploadDialog(BuildContext context) async {
  final enabled = AppConfig.instance.webServiceEnable;
  // 已开启过但服务没真正跑起来（典型：上次启动失败、或从后台被系统回收）：
  // 地址看起来正常但电脑连不上，这里先补一次启动。
  if (enabled && !WebService().isRunning) {
    try {
      await WebService().start(
        WebServiceConfig(
          httpPort: AppConfig.instance.webPort,
          enabled: true,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('wifi_upload_start_failed_arg', [e])),
        ),
      );
      return;
    }
    // 上面可能 await 过一次启动，这里补 mounted 校验再继续用 context
    if (!context.mounted) return;
  }
  if (!enabled) {
    final start = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('wifi_upload')),
        content: Text(AppI18n.t('wifi_upload_need_web_service')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppI18n.t('enable')),
          ),
        ],
      ),
    );
    if (start != true) return;
    try {
      AppConfig.instance.webServiceEnable = true;
      await WebService().start(
        WebServiceConfig(
          httpPort: AppConfig.instance.webPort,
          enabled: true,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('wifi_upload_start_failed_arg', [e]))),
      );
      return;
    }
  }

  final addresses = await NetworkUtils.getLocalIPAddress();
  if (!context.mounted) return;
  final port = AppConfig.instance.webPort;
  final urls = addresses
      .map((ip) => 'http://$ip:$port$wifiUploadPath')
      .toList(growable: false);

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(AppI18n.t('wifi_upload')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppI18n.t('wifi_upload_hint'),
            style: Theme.of(dialogContext).textTheme.bodySmall,
          ),
          // iOS：首次需允许「本地网络」权限，且传输期间要保持应用在前台
          // （后台会被系统挂起，HTTP 服务随之停止）。
          if (Platform.isIOS) ...[
            const SizedBox(height: 8),
            Text(
              AppI18n.t('wifi_upload_ios_hint'),
              style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                color: Theme.of(dialogContext).colorScheme.outline,
              ),
            ),
          ],
          // 0.0.0.0 绑定失败时会静默回退到 127.0.0.1，服务「启动成功」
          // 却只有本机能连。把这个状态明确告诉用户，避免只看到
          //「电脑打不开」却找不到原因。
          if (WebService().isLoopbackOnly) ...[
            const SizedBox(height: 8),
            Text(
              AppI18n.t('wifi_upload_loopback_only'),
              style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                color: Theme.of(dialogContext).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (urls.isEmpty)
            Text(AppI18n.t('wifi_upload_no_address'))
          else
            for (final url in urls)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: SelectableText(
                  url,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
        ],
      ),
      actions: [
        if (urls.isNotEmpty) ...[
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: urls.first));
              if (!dialogContext.mounted) return;
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                SnackBar(content: Text(AppI18n.t('wifi_upload_copied'))),
              );
            },
            child: Text(AppI18n.t('copy')),
          ),
          TextButton(
            onPressed: () async {
              final uri = Uri.tryParse(urls.first);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            child: Text(AppI18n.t('open_in_browser')),
          ),
        ],
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(AppI18n.t('confirm')),
        ),
      ],
    ),
  );
}
