import 'package:material_ui/material_ui.dart';

import 'package:legava/view_models/read/page/entities/page_direction.dart';

import 'horizontal_page_delegate.dart';

class NoAnimPageDelegate extends HorizontalPageDelegate {
  NoAnimPageDelegate(super.readView);

  @override
  void onAnimStart(int animationSpeed) {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
    stopScroll();
  }

  @override
  void setBitmap() {}

  @override
  void nextPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasNext()) return;
    setDirection(PageDirection.next);
    onAnimStart(animationSpeed);
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasPrev()) return;
    setDirection(PageDirection.prev);
    onAnimStart(animationSpeed);
  }

  @override
  void onDraw(Canvas canvas) {}

  @override
  void onAnimStop() {}
}
