import 'package:flutter/material.dart';
import 'package:legava_flutter/helpers/config/app_config.dart'; // AppConfig

/// 点击动作配置对话框 - 对应原 Android 项目的 ClickActionConfigDialog.kt
class ClickActionConfigDialog extends StatefulWidget {
  const ClickActionConfigDialog({super.key});

  @override
  State<ClickActionConfigDialog> createState() =>
      _ClickActionConfigDialogState();
}

class _ClickActionConfigDialogState extends State<ClickActionConfigDialog> {
  // 点击动作列表（对应原项目 Line 25-41）
  final Map<int, String> actions = {
    -1: '无动作',
    0: '显示菜单',
    1: '下一页',
    2: '上一页',
    3: '下一章',
    4: '上一章',
    5: '朗读上一段',
    6: '朗读下一段',
    7: '添加书签',
    8: '编辑内容',
    9: '替换开关',
    10: '目录',
    11: '搜索内容',
    12: '同步进度',
    13: '朗读暂停/继续',
  };

  late int _clickActionTL; // 左上
  late int _clickActionTC; // 中上
  late int _clickActionTR; // 右上
  late int _clickActionML; // 左中
  late int _clickActionMC; // 中间
  late int _clickActionMR; // 右中
  late int _clickActionBL; // 左下
  late int _clickActionBC; // 中下
  late int _clickActionBR; // 右下

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance;
    _clickActionTL = config.clickActionTL;
    _clickActionTC = config.clickActionTC;
    _clickActionTR = config.clickActionTR;
    _clickActionML = config.clickActionML;
    _clickActionMC = config.clickActionMC;
    _clickActionMR = config.clickActionMR;
    _clickActionBL = config.clickActionBL;
    _clickActionBC = config.clickActionBC;
    _clickActionBR = config.clickActionBR;
  }

  @override
  void dispose() {
    AppConfig.instance.detectClickArea();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Text(
                      '点击动作配置',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              // 3x3 网格布局
              Flexible(
                child: GridView.count(
                  crossAxisCount: 3,
                  padding: const EdgeInsets.all(16),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    _buildClickZone('左上', _clickActionTL, (action) {
                      setState(() => _clickActionTL = action);
                      AppConfig.instance.clickActionTL = action;
                    }),
                    _buildClickZone('中上', _clickActionTC, (action) {
                      setState(() => _clickActionTC = action);
                      AppConfig.instance.clickActionTC = action;
                    }),
                    _buildClickZone('右上', _clickActionTR, (action) {
                      setState(() => _clickActionTR = action);
                      AppConfig.instance.clickActionTR = action;
                    }),
                    _buildClickZone('左中', _clickActionML, (action) {
                      setState(() => _clickActionML = action);
                      AppConfig.instance.clickActionML = action;
                    }),
                    _buildClickZone('中间', _clickActionMC, (action) {
                      setState(() => _clickActionMC = action);
                      AppConfig.instance.clickActionMC = action;
                    }),
                    _buildClickZone('右中', _clickActionMR, (action) {
                      setState(() => _clickActionMR = action);
                      AppConfig.instance.clickActionMR = action;
                    }),
                    _buildClickZone('左下', _clickActionBL, (action) {
                      setState(() => _clickActionBL = action);
                      AppConfig.instance.clickActionBL = action;
                    }),
                    _buildClickZone('中下', _clickActionBC, (action) {
                      setState(() => _clickActionBC = action);
                      AppConfig.instance.clickActionBC = action;
                    }),
                    _buildClickZone('右下', _clickActionBR, (action) {
                      setState(() => _clickActionBR = action);
                      AppConfig.instance.clickActionBR = action;
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildClickZone(String label, int action, Function(int) onTap) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return GestureDetector(
      onTap: () => _showActionSelector(label, action, onTap),
      child: Container(
        decoration: BoxDecoration(
          color: isLight
              ? Colors.white.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isLight ? Colors.black87 : Colors.white70,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              actions[action] ?? '无动作',
              style: TextStyle(
                fontSize: 12,
                color: isLight ? Colors.blue : Colors.lightBlue,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showActionSelector(
    String label,
    int currentAction,
    Function(int) onSelect,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isLight = Theme.of(context).brightness == Brightness.light;
        final bgColor =
            isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
        final textColor = isLight ? Colors.black87 : Colors.white70;

        return GestureDetector(
          // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
          onTap: () => Navigator.pop(context),
          behavior: HitTestBehavior.opaque,
          child: Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: bgColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(12)),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部标题栏
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                    child: Row(
                      children: [
                        Text(
                          '$label - 选择动作',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon:
                              Icon(Icons.close, color: textColor, size: 20),
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: actions.length,
                      itemBuilder: (context, index) {
                        final entry = actions.entries.elementAt(index);
                        final isSelected = entry.key == currentAction;
                        return ListTile(
                          leading: Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: isSelected
                                ? Theme.of(context).primaryColor
                                : null,
                          ),
                          title: Text(entry.value),
                          onTap: () {
                            Navigator.pop(context);
                            onSelect(entry.key);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }
}
