/// 规则订阅主页面 - 对应原项目的 RuleSubActivity.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/i18n_format_extension.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rule_sub.dart';
import 'package:legava/ui/association/import_book_source_dialog.dart';
import 'package:legava/ui/association/import_replace_rule_dialog.dart';
import 'package:legava/ui/association/import_rss_source_dialog.dart';
import 'package:legava/ui/rss/subscription/rule_sub_adapter.dart';
import 'package:legava/utils/app_toast.dart';

/// 规则订阅主页面
class RuleSubActivity extends StatefulWidget {
  const RuleSubActivity({super.key});

  @override
  State<RuleSubActivity> createState() => _RuleSubActivityState();
}

class _RuleSubActivityState extends State<RuleSubActivity>
    implements RuleSubCallback {
  List<RuleSub> subscriptions = [];
  StreamSubscription<List<RuleSub>>? _subscriptionsStream;

  @override
  void initState() {
    super.initState();
    _listenSubscriptionsStream();
  }

  @override
  void dispose() {
    unawaited(_subscriptionsStream?.cancel());
    super.dispose();
  }

  /// 监听规则订阅数据变化，使用 Stream 替代 .first
  void _listenSubscriptionsStream() {
    unawaited(_subscriptionsStream?.cancel());
    _subscriptionsStream = appDb.ruleSubDao.flowAll().listen((subs) {
      if (mounted) {
        setState(() {
          subscriptions = subs;
        });
      }
    });
  }

  /// 显示编辑对话框
  Future<void> _showEditDialog([RuleSub? ruleSub]) async {
    final nameController = TextEditingController(text: ruleSub?.name ?? '');
    final urlController = TextEditingController(text: ruleSub?.url ?? '');
    final intervalController = TextEditingController(
      text: (ruleSub?.updateInterval ?? 0).toString(),
    );
    int selectedType = ruleSub?.type ?? 0;
    bool autoUpdate = ruleSub?.autoUpdate ?? false;
    bool silentUpdate = ruleSub?.silentUpdate ?? false;
    if (autoUpdate && ruleSub?.updateInterval == 0) {
      intervalController.text = '24';
    }

    try {
      final result = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => AlertDialog(
          // 对齐原项目 RuleSubActivity.kt:95: alert(R.string.rule_subscription)
          // R.string.rule_subscription = "规则订阅"
          title: Text('rule_subscription'.getString(context)),
          content: StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              // 上游 dialog_rule_sub_edit.xml 的联动：
              // autoUpdate 关 → interval=0 且 silent 禁用；interval=0 → silent 关。
              void onAutoChanged(bool value) {
                setDialogState(() {
                  autoUpdate = value;
                  if (!value) {
                    intervalController.text = '0';
                    silentUpdate = false;
                  } else if (intervalController.text == '0' ||
                      intervalController.text.isEmpty) {
                    intervalController.text = '24';
                  }
                });
              }

              void onIntervalChanged(String value) {
                setDialogState(() {
                  if (int.tryParse(value) == 0) silentUpdate = false;
                });
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: selectedType,
                    decoration: InputDecoration(
                      labelText: 'type'.getString(dialogContext),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text('book_source'.getString(dialogContext)),
                      ),
                      DropdownMenuItem(
                        value: 1,
                        child: Text('rss_source'.getString(dialogContext)),
                      ),
                      DropdownMenuItem(
                        value: 2,
                        child: Text('replace_rule'.getString(dialogContext)),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) selectedType = value;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'name'.getString(dialogContext),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlController,
                    decoration: const InputDecoration(labelText: 'URL'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('auto_update'.getString(dialogContext)),
                    value: autoUpdate,
                    onChanged: onAutoChanged,
                  ),
                  TextField(
                    controller: intervalController,
                    enabled: autoUpdate,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'update_interval'.getString(dialogContext),
                    ),
                    onChanged: onIntervalChanged,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('silent_update'.getString(dialogContext)),
                    value: silentUpdate,
                    onChanged: autoUpdate
                        ? (value) => setDialogState(() => silentUpdate = value)
                        : null,
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop({
                  'type': selectedType,
                  'name': nameController.text,
                  'url': urlController.text,
                  'autoUpdate': autoUpdate,
                  'silentUpdate': silentUpdate,
                  'updateInterval': int.tryParse(intervalController.text) ?? 0,
                });
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );

      if (result == null || !mounted) return;

      final newRuleSub = ruleSub ?? RuleSub();
      newRuleSub.type = result['type'] as int;
      newRuleSub.name = result['name'] as String;
      newRuleSub.url = result['url'] as String;
      newRuleSub.autoUpdate = result['autoUpdate'] as bool;
      newRuleSub.silentUpdate = result['silentUpdate'] as bool;
      newRuleSub.updateInterval = result['updateInterval'] as int;

      // 检查URL是否已存在
      final existing = await appDb.ruleSubDao.findByUrl(newRuleSub.url);
      if (existing != null && existing.id != newRuleSub.id) {
        if (!mounted) return;
        // 对齐原项目 RuleSubActivity.kt:114:
        //   "${getString(R.string.url_already)}(${rs.name})"
        // R.string.url_already = "此 URL 已订阅"
        AppToast.showMessage(
          'url_already_subscribed_arg'.getStringFormat(context, [
            existing.name,
          ]),
        );
        return;
      }

      // 保存
      if (ruleSub == null) {
        final maxOrder = await appDb.ruleSubDao.maxOrder;
        newRuleSub.customOrder = maxOrder + 1;
      }
      await appDb.ruleSubDao.insertRuleSub(ruleSub: newRuleSub);

      // Stream 监听会自动更新 UI
    } finally {
      nameController.dispose();
      urlController.dispose();
      intervalController.dispose();
    }
  }

  /// 打开订阅（导入）（对应原项目 Line 80-92）
  void _openSubscription(RuleSub ruleSub) {
    // 根据类型显示不同的导入对话框
    switch (ruleSub.type) {
      case 0:
        // 导入书源（对应原项目 Line 82-84）
        unawaited(
          showDialog(
            context: context,
            builder: (context) => ImportBookSourceDialog(source: ruleSub.url),
          ),
        );
        break;
      case 1:
        // 导入订阅源（对应原项目 Line 85-87）
        unawaited(
          showDialog(
            context: context,
            builder: (context) => ImportRssSourceDialog(source: ruleSub.url),
          ),
        );
        break;
      case 2:
        // 导入替换规则（对应原项目 Line 88-90）
        unawaited(
          showDialog(
            context: context,
            builder: (context) => ImportReplaceRuleDialog(source: ruleSub.url),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('rule_subscription'.getString(context)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showEditDialog(),
            tooltip: 'add'.getString(context),
          ),
        ],
      ),
      body: RuleSubAdapter(subscriptions: subscriptions, callback: this),
    );
  }

  // RuleSubCallback 接口实现

  @override
  void openSubscription(RuleSub ruleSub) {
    _openSubscription(ruleSub);
  }

  @override
  void editSubscription(RuleSub ruleSub) {
    unawaited(_showEditDialog(ruleSub));
  }

  @override
  Future<void> delSubscription(RuleSub ruleSub) async {
    await appDb.ruleSubDao.deleteRuleSub(ruleSub: ruleSub);
    // Stream 监听会自动更新 UI
  }

  @override
  Future<void> updateSourceSub(List<RuleSub> ruleSubs) async {
    await appDb.ruleSubDao.updateRuleSub(ruleSubList: ruleSubs);
    // Stream 监听会自动更新 UI
  }

  @override
  Future<void> upOrder() async {
    for (var i = 0; i < subscriptions.length; i++) {
      subscriptions[i].customOrder = i + 1;
    }
    await appDb.ruleSubDao.updateRuleSub(ruleSubList: subscriptions);
    // Stream 监听会自动更新 UI
  }
}
