/// 倍速选择菜单（对应上游 `VideoPlayer.kt` 右侧速度抽屉）
///
/// 上游档位固定为 8 档；主页面与直链页共用同一份实现，避免两处档位漂移。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';


/// 上游倍速档位，顺序与 `VideoPlayer.kt` 一致
const List<double> videoSpeedOptions = <double>[
  3.0,
  2.5,
  2.0,
  1.5,
  1.25,
  1.0,
  0.75,
  0.5,
];

/// 弹出倍速菜单，返回选中的倍速（null 表示取消）
Future<double?> showVideoSpeedMenu(
  BuildContext context, {
  required double current,
}) {
  return showModalBottomSheet<double>(
    context: context,
    backgroundColor: const Color(0xE6222222),
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'playback_speed'.getString(ctx),
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
          ...videoSpeedOptions.map(
            (speed) => ListTile(
              dense: true,
              title: Text(
                _label(speed),
                style: TextStyle(
                  color: speed == current ? Colors.amber : Colors.white,
                  fontSize: 15,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(speed),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 档位文案：`1X` / `0.75X`（与上游一致）
String videoSpeedLabel(double speed) => _label(speed);

String _label(double speed) =>
    '${speed == speed.roundToDouble() ? speed.toInt() : speed}X';
