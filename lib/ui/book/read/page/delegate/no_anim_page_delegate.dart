import 'package:flutter/material.dart';

import '../entities/page_direction.dart';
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

  Future<void> _asyncSetBitmap() async {}

  @override
  void nextPageByAnim(int animationSpeed) {
    abortAnim();
    isCancel = false;
    if (!hasNext()) return;
    setDirection(PageDirection.next);
    onAnimStart(animationSpeed);
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    abortAnim();
    isCancel = false;
    if (!hasPrev()) return;
    setDirection(PageDirection.prev);
    onAnimStart(animationSpeed);
  }

  @override
  void onDraw(Canvas canvas) {}

  @override
  void onAnimStop() {}
}
