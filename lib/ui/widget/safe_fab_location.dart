/// 避让 iOS Home Indicator 的 FAB 位置
///
/// 默认 endFloat 距底 16dp，在 iOS 34dp 手势区内且会压住列表最后一项；
/// 这里在 endDocked 基础上再扣除 minViewPadding.bottom，
/// 保证按钮完整落在可点击区域。
library;

import 'package:material_ui/material_ui.dart';

class SafeFabLocation extends FloatingActionButtonLocation {
  const SafeFabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    final base = FloatingActionButtonLocation.endDocked.getOffset(geometry);
    return Offset(base.dx, base.dy - geometry.minViewPadding.bottom);
  }
}
