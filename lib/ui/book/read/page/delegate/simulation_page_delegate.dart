import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'horizontal_page_delegate.dart';
import '../entities/page_direction.dart';
import '../entities/text_page.dart';

/// 仿真翻页代理 - 对应原 Android 项目的 SimulationPageDelegate.kt
///
/// 实现了完整的仿真翻页效果，包括：
/// - 贝塞尔曲线翻页路径计算
/// - 渐变阴影效果（前页阴影、背面阴影、折线阴影）
/// - 翻页背面渲染（镜像 + 颜色矩阵变换）
class SimulationPageDelegate extends HorizontalPageDelegate {
  SimulationPageDelegate(super.readView) {
    // 初始化贝塞尔曲线相关点
    mBezierStart1 = Offset.zero;
    mBezierControl1 = Offset.zero;
    mBezierVertex1 = Offset.zero;
    mBezierEnd1 = Offset.zero;
    mBezierStart2 = Offset.zero;
    mBezierControl2 = Offset.zero;
    mBezierVertex2 = Offset.zero;
    mBezierEnd2 = Offset.zero;
    _mTouchX = 0.1; // 不让x,y为0,否则在点计算时会有问题
    _mTouchY = 0.1;
  }

  // 贝塞尔曲线相关点（对应原项目 Line 33-61）
  late Offset mBezierStart1;
  late Offset mBezierControl1;
  late Offset mBezierVertex1;
  late Offset mBezierEnd1;
  late Offset mBezierStart2;
  late Offset mBezierControl2;
  late Offset mBezierVertex2;
  late Offset mBezierEnd2;

  // 中点和角落坐标
  double mMiddleX = 0;
  double mMiddleY = 0;
  int mCornerX = 0;
  int mCornerY = 0;

  // 是否是右上或左下角落
  bool mIsRtOrLb = false;

  // 触摸点到角落的距离
  double mTouchToCornerDis = 0;

  // 最大长度（对角线长度）
  double mMaxLength = 0;

  // 旋转角度
  double mDegrees = 0;

  // 内部触摸点（不让x,y为0,否则在点计算时会有问题，对应原项目 Line 29-30）
  double _mTouchX = 0.1;
  double _mTouchY = 0.1;

  // 背面颜色矩阵 - 对齐原项目 Line 67-76 的 ColorMatrix（单位矩阵，无颜色变换）
  static const List<double> _backColorMatrix = [
    1, 0, 0, 0, 0, // R
    0, 1, 0, 0, 0, // G
    0, 0, 1, 0, 0, // B
    0, 0, 0, 1, 0, // A
  ];

  // ---- 阴影颜色定义（对应原项目 Line 110-141 的 GradientDrawable 初始化）----

  // 折线阴影颜色：从半透明深灰到全透明深灰
  // 对应原项目 mFolderShadowColors: intArrayOf(0x333333, -0x4fcccccd)
  // 0x333333 = 0x00333333 (透明), -0x4fcccccd = 0xB0333333 (半透明)
  static const Color _folderShadowStart = Color(0xB0333333);
  static const Color _folderShadowEnd = Color(0x00333333);

  // 背面阴影颜色：从不透明极深灰到全透明极深灰
  // 对应原项目 mBackShadowColors: intArrayOf(-0xeeeeef, 0x111111)
  // -0xeeeeef = 0xFF111111 (不透明), 0x111111 = 0x00111111 (透明)
  static const Color _backShadowStart = Color(0xFF111111);
  static const Color _backShadowEnd = Color(0x00111111);

  // 前面阴影颜色：从50%透明极深灰到全透明极深灰
  // 对应原项目 mFrontShadowColors: intArrayOf(-0x7feeeeef, 0x111111)
  // -0x7feeeeef = 0x80111111 (50%透明), 0x111111 = 0x00111111 (透明)
  static const Color _frontShadowStart = Color(0x80111111);
  static const Color _frontShadowEnd = Color(0x00111111);

  // 阴影宽度常量（对应原项目中使用的 25 像素）
  static const double _shadowWidth = 25.0;

  // ---- 翻页阴影 Paint 缓存（避免每帧创建新 Paint 对象）----
  // shader 依赖 rect，每次绘制只更新 shader，复用 Paint 对象
  // 对应原项目 PaintPool 的复用思想（Flutter 优化方案：实例字段缓存）
  final Paint _backShadowPaint = Paint();
  final Paint _frontShadowPaint1 = Paint();
  final Paint _frontShadowPaint2 = Paint();
  final Paint _folderShadowPaint = Paint();

  // 背面颜色矩阵 Paint（ColorFilter 固定，配置不变，使用 static final）
  // 对应原项目 Line 326: canvas.drawBitmap(bitmap, mMatrix, mPaint)
  static final Paint _backColorPaint = Paint()
    ..colorFilter = const ColorFilter.matrix(_backColorMatrix);

  @override
  void setViewSize(int width, int height) {
    super.setViewSize(width, height);
    mMaxLength = math.sqrt(
      math.pow(viewWidth, 2) + math.pow(viewHeight, 2),
    );
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    // 对应原项目：自动翻页 PREV 始终使用右下角
    // 覆盖基类的 prevPageByAnim，在 setDirection 之前手动设置角落为右下角
    abortAnim();
    if (!hasPrev()) return;
    readView.setStartPoint(0.0, viewHeight.toDouble(), invalidate: false);
    // 手动设置右下角，不走 setDirection 的左侧角逻辑
    mCornerX = viewWidth;
    mCornerY = viewHeight;
    mIsRtOrLb = true;
    mDirection = PageDirection.prev;
    onAnimStart(animationSpeed);
  }

  @override
  void setDirection(PageDirection direction) {
    // 对应原项目 SimulationPageDelegate.setDirection Line 188-206
    // 原项目 PREV 方向始终使用右侧角（"上一页滑动不出现对角"）
    // Flutter 扩展支持左侧角，使触摸左侧时卷曲从左侧开始
    super.setDirection(direction);
    switch (direction) {
      case PageDirection.prev:
        if (startX <= viewWidth / 2) {
          // 左半边起始：使用左侧角（Flutter 扩展）
          _calcCornerXY(startX.toDouble(), startY.toDouble());
        } else {
          // 右半边起始：使用右侧角（对齐原项目）
          _calcCornerXY(startX.toDouble(), viewHeight.toDouble());
        }
        break;
      case PageDirection.next:
        // 下一页：如果起始点在左半边，翻页角在右侧
        if (viewWidth / 2 > startX) {
          _calcCornerXY(
            (viewWidth - startX).toDouble(),
            startY,
          );
        }
        break;
      default:
        break;
    }
  }

  @override
  void onTouch(dynamic event) {
    // 对应原项目 SimulationPageDelegate.onTouch Line 160-200
    // 原项目先调用 super.onTouch(event)，再处理自己的逻辑
    // 这样 mDirection 在 touchY 调整之前就已经被设置好
    if (event is! Map<String, dynamic>) return;

    final action = event['action'] as String?;

    // 在 super.onTouch 之前保存 isCancel 状态
    final prevCancel = isCancel;

    // 先调用 super.onTouch，确保方向检测和 mDirection 设置在 touchY 调整之前
    super.onTouch(event);

    // 取消锁定：一旦 isCancel=true，不允许在当前手势中翻转回 false
    // 防止手指抖动导致意外完成翻页（左侧角 PREV 取消时尤其容易发生）
    // 仅对 move 事件生效，up 事件需要使用最终的 isCancel 值
    if (action == 'move' && prevCancel && !isCancel) {
      isCancel = true;
    }

    switch (action) {
      case 'down':
        // 对应原项目 ACTION_DOWN Line 165-168
        // 原项目在 ACTION_DOWN 时就调用 calcCornerXY(event.x, event.y)
        // 这确保了 corner 在方向确定之前就被设置好
        final x = event['x'] as double? ?? readView.touchX;
        final y = event['y'] as double? ?? readView.touchY;
        _calcCornerXY(x, y);
        break;

      case 'move':
        // 对应原项目 ACTION_MOVE Line 172-184
        // 原项目 PREV 始终使用右下角，所以 mDirection==PREV 时强制 touchY=viewHeight 是正确的
        // Flutter 扩展支持左侧角，需要根据区域决定 touchY 的强制方向：
        // - 角落区域（上1/3或下1/3）：不强制 touchY，让对角线自然形成三角形翻卷
        // - 中间区域（1/3到2/3）：强制 touchY 到 mCornerY，产生水平翻卷（垂直翻卷效果）
        // - 右侧角 PREV：保持原项目行为，强制 touchY 到底部（不出现对角）
        if (startY > viewHeight / 3 && startY < viewHeight * 2 / 3) {
          // 中间区域滑动时，强制 touchY 到对应角落，产生水平翻卷
          if (mCornerX == 0) {
            // 左侧角中间区域：强制 touchY 到 mCornerY，使 touchY≈mCornerY 产生水平翻卷
            readView.setTouchPoint(
              readView.touchX,
              mCornerY > 0 ? viewHeight.toDouble() : 1.0,
            );
          } else if (mCornerY > 0) {
            readView.setTouchPoint(readView.touchX, viewHeight.toDouble());
          } else {
            readView.setTouchPoint(readView.touchX, 1.0);
          }
        } else if (mDirection == PageDirection.prev && mCornerX > 0) {
          // 右侧角 PREV：保持原项目行为，强制 touchY 到底部（不出现对角）
          readView.setTouchPoint(readView.touchX, viewHeight.toDouble());
        }
        // 上1/3到1/2区域且NEXT方向，强制 touchY 到顶部
        if (startY > viewHeight / 3 &&
            startY < viewHeight / 2 &&
            mDirection == PageDirection.next) {
          readView.setTouchPoint(readView.touchX, 1.0);
        }
        break;

      case 'up':
      case 'cancel':
        // 对应原项目 ACTION_UP/CANCEL: onAnimStart(defaultAnimationSpeed)
        // 注意：super.onTouch 已经处理了 onAnimStart，这里不需要再调用
        break;
    }
  }

  @override
  void onAnimStart(int animationSpeed) {
    // 对应原项目 SimulationPageDelegate.onAnimStart Line 208-239
    final (dx, dy) = _calculateScrollDistance();
    startScroll(touchX, touchY, dx.toDouble(), dy.toDouble(), animationSpeed);
  }

  /// 计算滚动距离（对应原项目 Line 208-239）
  ///
  /// 原项目 PREV 始终使用右侧角，dx 公式仅针对右侧角设计。
  /// Flutter 扩展左侧角后，需要调整取消时的 dx 方向：
  /// - 右侧角 PREV 取消：dx = -(viewWidth + touchX)（负值，触摸点向左移出屏幕，翻卷收回）
  /// - 左侧角 PREV 取消：dx = -touchX（负值，触摸点向左回到左边缘，翻卷收回）
  /// 完成翻页时，左侧角和右侧角 PREV 的 dx 相同：
  /// - dx = viewWidth - touchX（正值，触摸点向右移动完成翻页）
  (int, int) _calculateScrollDistance() {
    double dx;
    double dy;

    if (isCancel) {
      if (mCornerX > 0 && mDirection == PageDirection.next) {
        dx = (viewWidth - touchX);
      } else {
        dx = -touchX;
      }
      if (mDirection != PageDirection.next) {
        // PREV 取消
        if (mCornerX == 0) {
          // 左侧角 PREV 取消：触摸点向左回到左边缘，翻卷收回
          dx = -touchX;
        } else {
          // 右侧角 PREV 取消：触摸点向左移出屏幕，翻卷收回
          dx = -(viewWidth + touchX);
        }
      }
      dy = mCornerY > 0 ? (viewHeight - touchY) : -touchY;
    } else {
      if (mCornerX > 0 && mDirection == PageDirection.next) {
        dx = -(viewWidth + touchX);
      } else {
        dx = viewWidth - touchX;
      }
      // 原项目公式对左侧角和右侧角都适用
      dy = mCornerY > 0 ? (viewHeight - touchY) : (1 - touchY);
    }

    return (dx.toInt(), dy.toInt());
  }

  @override
  void onDraw(Canvas canvas) {
    // 对应原项目 SimulationPageDelegate.onDraw Line 247-268
    if (!isRunning) return;
    drawPageBackground(canvas);

    // 注意：原项目在 setDirection 中计算翻页角，onDraw 中不再重新计算
    // _calcCornerXY 已在 setDirection 中调用，此处只计算贝塞尔曲线控制点
    _calcPoints();

    // 检查关键贝塞尔点是否有效，防止 NaN 导致崩溃
    if (mBezierStart1.dx.isNaN || mBezierStart1.dy.isNaN ||
        mBezierStart2.dx.isNaN || mBezierStart2.dy.isNaN ||
        mBezierControl1.dx.isNaN || mBezierControl1.dy.isNaN ||
        mBezierControl2.dx.isNaN || mBezierControl2.dy.isNaN ||
        mBezierEnd1.dx.isNaN || mBezierEnd1.dy.isNaN ||
        mBezierEnd2.dx.isNaN || mBezierEnd2.dy.isNaN ||
        _mTouchX.isNaN || _mTouchY.isNaN ||
        mTouchToCornerDis.isNaN) {
      return;
    }

    switch (mDirection) {
      case PageDirection.next:
        _drawCurrentPageArea(canvas, curTextPage);
        _drawNextPageAreaAndShadow(canvas, nextTextPage);
        _drawCurrentPageShadow(canvas);
        _drawCurrentBackArea(canvas, curTextPage);
        break;

      case PageDirection.prev:
        if (mCornerX == 0) {
          // 左侧角 PREV：卷曲从左侧开始，当前页在外侧（未卷曲区域），
          // 前一页在内侧（卷曲区域），与右侧角 PREV 的页面分配相反
          _drawCurrentPageArea(canvas, curTextPage);
          _drawNextPageAreaAndShadow(canvas, prevTextPage);
          _drawCurrentPageShadow(canvas);
          _drawCurrentBackArea(canvas, curTextPage);
        } else {
          // 右侧角 PREV：与原项目逻辑一致
          _drawCurrentPageArea(canvas, prevTextPage);
          _drawNextPageAreaAndShadow(canvas, curTextPage);
          _drawCurrentPageShadow(canvas);
          _drawCurrentBackArea(canvas, prevTextPage);
        }
        break;

      default:
        break;
    }
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

  /// 计算角落坐标（对应原项目 Line 513-518）
  void _calcCornerXY(double x, double y) {
    mCornerX = x <= viewWidth / 2 ? 0 : viewWidth;
    mCornerY = y <= viewHeight / 2 ? 0 : viewHeight;
    mIsRtOrLb =
        (mCornerX == 0 && mCornerY == viewHeight) ||
        (mCornerY == 0 && mCornerX == viewWidth);
  }

  /// 计算贝塞尔曲线控制点（对应原项目 Line 520-597）
  ///
  /// 使用镜像法支持左侧角：原项目的贝塞尔曲线算法仅针对右侧角设计，
  /// 当 mCornerX=0 时，mCornerX - mMiddleX 接近0导致除零错误。
  /// 解决方案：将左侧角坐标镜像到右侧进行计算，再将结果镜像回来。
  void _calcPoints() {
    _mTouchX = touchX;
    _mTouchY = touchY;

    // 镜像法：左侧角时将X坐标镜像到右侧进行计算
    final isLeftCorner = mCornerX == 0;
    if (isLeftCorner) {
      _mTouchX = viewWidth - _mTouchX;
      mCornerX = viewWidth;
    }

    mMiddleX = (_mTouchX + mCornerX) / 2;
    mMiddleY = (_mTouchY + mCornerY) / 2;

    // 计算第一个贝塞尔控制点（对应原项目 Line 526-528）
    final denominator1 = (mCornerX - mMiddleX);
    if (denominator1 == 0) {
      // 触摸点在角落位置，卷曲应完全收回
      // 将贝塞尔点设为 NaN，让 onDraw 的 NaN 检查跳过绘制
      _invalidateBezierPoints();
      return;
    }
    mBezierControl1 = Offset(
      mMiddleX -
          (mCornerY - mMiddleY) * (mCornerY - mMiddleY) / denominator1,
      mCornerY.toDouble(),
    );

    // 计算第二个贝塞尔控制点（对应原项目 Line 529-538）
    mBezierControl2 = Offset(mCornerX.toDouble(), 0);
    final f4 = mCornerY - mMiddleY;
    if (f4 == 0) {
      mBezierControl2 = Offset(
        mCornerX.toDouble(),
        mMiddleY - (mCornerX - mMiddleX) * (mCornerX - mMiddleX) / 0.1,
      );
    } else {
      mBezierControl2 = Offset(
        mCornerX.toDouble(),
        mMiddleY -
            (mCornerX - mMiddleX) * (mCornerX - mMiddleX) / (mCornerY - mMiddleY),
      );
    }

    // 计算贝塞尔起点1（对应原项目 Line 539-540）
    mBezierStart1 = Offset(
      mBezierControl1.dx - (mCornerX - mBezierControl1.dx) / 2,
      mCornerY.toDouble(),
    );

    // 固定左边上下两个点（对应原项目 Line 543-575）
    if (_mTouchX > 0 && _mTouchX < viewWidth) {
      if (mBezierStart1.dx < 0 || mBezierStart1.dx > viewWidth) {
        if (mBezierStart1.dx < 0) {
          mBezierStart1 = Offset(viewWidth - mBezierStart1.dx, mBezierStart1.dy);
        }

        final f1 = (mCornerX - _mTouchX).abs();
        final f2 = viewWidth * f1 / mBezierStart1.dx;
        _mTouchX = (mCornerX - f2).abs();

        final f3 =
            (mCornerX - _mTouchX).abs() * (mCornerY - _mTouchY).abs() / f1;
        _mTouchY = (mCornerY - f3).abs();

        mMiddleX = (_mTouchX + mCornerX) / 2;
        mMiddleY = (_mTouchY + mCornerY) / 2;

        mBezierControl1 = Offset(
          mMiddleX -
              (mCornerY - mMiddleY) *
                  (mCornerY - mMiddleY) /
                  (mCornerX - mMiddleX),
          mCornerY.toDouble(),
        );

        final f5 = mCornerY - mMiddleY;
        if (f5 == 0) {
          mBezierControl2 = Offset(
            mCornerX.toDouble(),
            mMiddleY -
                (mCornerX - mMiddleX) * (mCornerX - mMiddleX) / 0.1,
          );
        } else {
          mBezierControl2 = Offset(
            mCornerX.toDouble(),
            mMiddleY -
                (mCornerX - mMiddleX) *
                    (mCornerX - mMiddleX) /
                    (mCornerY - mMiddleY),
          );
        }

        mBezierStart1 = Offset(
          mBezierControl1.dx - (mCornerX - mBezierControl1.dx) / 2,
          mBezierStart1.dy,
        );
      }
    }

    // 计算贝塞尔起点2（对应原项目 Line 576-577）
    mBezierStart2 = Offset(
      mCornerX.toDouble(),
      mBezierControl2.dy - (mCornerY - mBezierControl2.dy) / 2,
    );

    // 计算触摸点到角落的距离（对应原项目 Line 579-582）
    mTouchToCornerDis = math.sqrt(
      math.pow(_mTouchX - mCornerX, 2) +
          math.pow(_mTouchY - mCornerY, 2),
    );

    // 计算贝塞尔终点（对应原项目 Line 584-591，使用 getCross 求交点）
    mBezierEnd1 = _getCross(
      Offset(_mTouchX, _mTouchY),
      mBezierControl1,
      mBezierStart1,
      mBezierStart2,
    );
    mBezierEnd2 = _getCross(
      Offset(_mTouchX, _mTouchY),
      mBezierControl2,
      mBezierStart1,
      mBezierStart2,
    );

    // 计算贝塞尔顶点（对应原项目 Line 593-596）
    mBezierVertex1 = Offset(
      (mBezierStart1.dx + 2 * mBezierControl1.dx + mBezierEnd1.dx) / 4,
      (2 * mBezierControl1.dy + mBezierStart1.dy + mBezierEnd1.dy) / 4,
    );
    mBezierVertex2 = Offset(
      (mBezierStart2.dx + 2 * mBezierControl2.dx + mBezierEnd2.dx) / 4,
      (2 * mBezierControl2.dy + mBezierStart2.dy + mBezierEnd2.dy) / 4,
    );

    // 镜像法：将所有X坐标镜像回来
    if (isLeftCorner) {
      mCornerX = 0;
      _mTouchX = viewWidth - _mTouchX;
      mMiddleX = viewWidth - mMiddleX;
      mBezierControl1 = Offset(viewWidth - mBezierControl1.dx, mBezierControl1.dy);
      mBezierControl2 = Offset(viewWidth - mBezierControl2.dx, mBezierControl2.dy);
      mBezierStart1 = Offset(viewWidth - mBezierStart1.dx, mBezierStart1.dy);
      mBezierStart2 = Offset(viewWidth - mBezierStart2.dx, mBezierStart2.dy);
      mBezierEnd1 = Offset(viewWidth - mBezierEnd1.dx, mBezierEnd1.dy);
      mBezierEnd2 = Offset(viewWidth - mBezierEnd2.dx, mBezierEnd2.dy);
      mBezierVertex1 = Offset(viewWidth - mBezierVertex1.dx, mBezierVertex1.dy);
      mBezierVertex2 = Offset(viewWidth - mBezierVertex2.dx, mBezierVertex2.dy);
    }
  }

  /// 将贝塞尔曲线点设为 NaN，使 onDraw 跳过绘制
  ///
  /// 当触摸点在角落位置（denominator1=0）时调用，
  /// 防止使用上一帧的贝塞尔点导致卷曲"冻结"
  void _invalidateBezierPoints() {
    mBezierStart1 = Offset(double.nan, double.nan);
    mBezierControl1 = Offset(double.nan, double.nan);
    mBezierVertex1 = Offset(double.nan, double.nan);
    mBezierEnd1 = Offset(double.nan, double.nan);
    mBezierStart2 = Offset(double.nan, double.nan);
    mBezierControl2 = Offset(double.nan, double.nan);
    mBezierVertex2 = Offset(double.nan, double.nan);
    mBezierEnd2 = Offset(double.nan, double.nan);
    _mTouchX = double.nan;
    _mTouchY = double.nan;
    mTouchToCornerDis = double.nan;
  }

  /// 求解直线P1P2和直线P3P4的交点坐标（对应原项目 Line 602-612）
  Offset _getCross(Offset p1, Offset p2, Offset p3, Offset p4) {
    // 二元函数通式：y = ax + b
    final dx12 = p2.dx - p1.dx;
    final dx34 = p4.dx - p3.dx;
    // 防止除零导致 NaN
    if (dx12 == 0 || dx34 == 0) return Offset.zero;
    final a1 = (p2.dy - p1.dy) / dx12;
    final b1 = (p1.dx * p2.dy - p2.dx * p1.dy) / (p1.dx - p2.dx);
    final a2 = (p4.dy - p3.dy) / dx34;
    final b2 = (p3.dx * p4.dy - p4.dx * p3.dy) / (p3.dx - p4.dx);
    final da = a1 - a2;
    if (da == 0) return Offset.zero;
    final crossX = (b2 - b1) / da;
    final crossY = a1 * crossX + b1;
    if (crossX.isNaN || crossY.isNaN) return Offset.zero;
    return Offset(crossX, crossY);
  }

  /// 构建当前页翻转区域的路径（对应原项目 mPath0）
  Path _buildPath0() {
    final path = Path();
    path.moveTo(mBezierStart1.dx, mBezierStart1.dy);
    path.quadraticBezierTo(
      mBezierControl1.dx,
      mBezierControl1.dy,
      mBezierEnd1.dx,
      mBezierEnd1.dy,
    );
    path.lineTo(_mTouchX, _mTouchY);
    path.lineTo(mBezierEnd2.dx, mBezierEnd2.dy);
    path.quadraticBezierTo(
      mBezierControl2.dx,
      mBezierControl2.dy,
      mBezierStart2.dx,
      mBezierStart2.dy,
    );
    path.lineTo(mCornerX.toDouble(), mCornerY.toDouble());
    path.close();
    return path;
  }

  /// 构建当前页翻转区域外的路径（对应原项目 clipOutPath / XOR）
  ///
  /// Flutter 的 clipPath 不支持 ClipOp.difference，
  /// 因此使用 Path.combine(PathOperation.difference) 来实现差集裁剪
  Path _buildPath0Difference() {
    final path0 = _buildPath0();
    final fullRect = Path()
      ..addRect(
        Rect.fromLTWH(0, 0, viewWidth.toDouble(), viewHeight.toDouble()),
      );
    return Path.combine(PathOperation.difference, fullRect, path0);
  }

  /// 围绕指定中心点旋转画布
  ///
  /// Flutter 的 Canvas.rotate 只接受弧度参数，不支持指定旋转中心，
  /// 因此需要先平移到原点、旋转、再平移回来
  void _rotateCanvas(Canvas canvas, double radians, double cx, double cy) {
    canvas.translate(cx, cy);
    canvas.rotate(radians);
    canvas.translate(-cx, -cy);
  }

  /// 绘制当前页区域（对应原项目 Line 486-508）
  ///
  /// 在翻转区域外绘制当前页内容（含 header/footer）
  void _drawCurrentPageArea(Canvas canvas, TextPage? page) {
    if (page == null) return;

    canvas.save();
    // 裁剪出翻转区域外的部分（对应原项目 clipOutPath / XOR）
    canvas.clipPath(_buildPath0Difference());
    drawFullPage(canvas, page);
    canvas.restore();
  }

  /// 绘制下一页区域和阴影（对应原项目 Line 438-483）
  ///
  /// 绘制翻页后露出的下一页内容，并在折线处添加渐变阴影
  void _drawNextPageAreaAndShadow(Canvas canvas, TextPage? page) {
    if (page == null) return;

    // 构建 path1：下一页可见区域（对应原项目 Line 443-449）
    final path1 = Path();
    path1.moveTo(mBezierStart1.dx, mBezierStart1.dy);
    path1.lineTo(mBezierVertex1.dx, mBezierVertex1.dy);
    path1.lineTo(mBezierVertex2.dx, mBezierVertex2.dy);
    path1.lineTo(mBezierStart2.dx, mBezierStart2.dy);
    path1.lineTo(mCornerX.toDouble(), mCornerY.toDouble());
    path1.close();

    // 计算旋转角度（对应原项目 Line 450-455）
    mDegrees =
        math.atan2(
          (mBezierControl1.dx - mCornerX).toDouble(),
          mBezierControl2.dy - mCornerY,
        ) *
        180 /
        math.pi;

    // 计算阴影边界（对应原项目 Line 456-467）
    double leftX;
    double rightX;
    LinearGradient backShadowGradient;
    if (mIsRtOrLb) {
      // 左下及右上
      leftX = mBezierStart1.dx;
      rightX = mBezierStart1.dx + mTouchToCornerDis / 4;
      backShadowGradient = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [_backShadowStart, _backShadowEnd],
      );
    } else {
      leftX = mBezierStart1.dx - mTouchToCornerDis / 4;
      rightX = mBezierStart1.dx;
      backShadowGradient = const LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: [_backShadowStart, _backShadowEnd],
      );
    }

    final path0 = _buildPath0();

    canvas.save();
    // 先裁剪到翻转区域内（对应原项目 clipPath(mPath0)）
    canvas.clipPath(path0, doAntiAlias: true);
    // 再裁剪到下一页可见区域（对应原项目 clipPath(mPath1, INTERSECT)）
    canvas.clipPath(path1, doAntiAlias: true);

    // 绘制下一页（含 header/footer）
    drawFullPage(canvas, page);

    // 绘制背面渐变阴影（对应原项目 Line 476-481）
    canvas.save();
    _rotateCanvas(
      canvas,
      mDegrees * math.pi / 180,
      mBezierStart1.dx,
      mBezierStart1.dy,
    );
    final shadowRect = Rect.fromLTRB(
      leftX,
      mBezierStart1.dy,
      rightX,
      mMaxLength + mBezierStart1.dy,
    );
    // 复用 _backShadowPaint，仅更新 shader（避免每帧创建新 Paint）
    _backShadowPaint.shader = backShadowGradient.createShader(shadowRect);
    canvas.drawRect(shadowRect, _backShadowPaint);
    canvas.restore();

    canvas.restore();
  }

  /// 绘制翻起页的阴影（对应原项目 Line 340-435）
  ///
  /// 在翻起的纸张边缘绘制渐变阴影，增加立体感
  void _drawCurrentPageShadow(Canvas canvas) {
    // 计算阴影角度（对应原项目 Line 341-345）
    final double degree;
    if (mIsRtOrLb) {
      degree = math.pi / 4 -
          math.atan2(
            mBezierControl1.dy - _mTouchY,
            _mTouchX - mBezierControl1.dx,
          );
    } else {
      degree = math.pi / 4 -
          math.atan2(
            _mTouchY - mBezierControl1.dy,
            _mTouchX - mBezierControl1.dx,
          );
    }

    // 翻起页阴影顶点与touch点的距离（对应原项目 Line 347-354）
    final d1 = _shadowWidth * 1.414 * math.cos(degree);
    final d2 = _shadowWidth * 1.414 * math.sin(degree);
    final x = _mTouchX + d1;
    final double y;
    if (mIsRtOrLb) {
      y = _mTouchY + d2;
    } else {
      y = _mTouchY - d2;
    }

    // ---- 第一段阴影：沿第一条贝塞尔曲线（对应原项目 Line 355-390）----
    final shadowPath1 = Path();
    shadowPath1.moveTo(x, y);
    shadowPath1.lineTo(_mTouchX, _mTouchY);
    shadowPath1.lineTo(mBezierControl1.dx, mBezierControl1.dy);
    shadowPath1.lineTo(mBezierStart1.dx, mBezierStart1.dy);
    shadowPath1.close();

    canvas.save();
    // 裁剪到翻转区域外（对应原项目 clipOutPath(mPath0)）
    canvas.clipPath(_buildPath0Difference());
    // 再裁剪到阴影区域（对应原项目 clipPath(mPath1, INTERSECT)）
    canvas.clipPath(shadowPath1);

    double leftX1;
    double rightX1;
    LinearGradient frontShadowGradient1;
    if (mIsRtOrLb) {
      leftX1 = mBezierControl1.dx;
      rightX1 = mBezierControl1.dx + _shadowWidth;
      frontShadowGradient1 = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [_frontShadowStart, _frontShadowEnd],
      );
    } else {
      leftX1 = mBezierControl1.dx - _shadowWidth;
      rightX1 = mBezierControl1.dx + 1;
      frontShadowGradient1 = const LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: [_frontShadowStart, _frontShadowEnd],
      );
    }

    final rotateDegrees1 = math.atan2(
          _mTouchX - mBezierControl1.dx,
          mBezierControl1.dy - _mTouchY,
        ) *
        180 /
        math.pi;

    _rotateCanvas(
      canvas,
      rotateDegrees1 * math.pi / 180,
      mBezierControl1.dx,
      mBezierControl1.dy,
    );
    final shadowRect1 = Rect.fromLTRB(
      leftX1,
      mBezierControl1.dy - mMaxLength,
      rightX1,
      mBezierControl1.dy,
    );
    // 复用 _frontShadowPaint1，仅更新 shader（避免每帧创建新 Paint）
    _frontShadowPaint1.shader = frontShadowGradient1.createShader(shadowRect1);
    canvas.drawRect(shadowRect1, _frontShadowPaint1);
    canvas.restore();

    // ---- 第二段阴影：沿第二条贝塞尔曲线（对应原项目 Line 392-434）----
    final shadowPath2 = Path();
    shadowPath2.moveTo(x, y);
    shadowPath2.lineTo(_mTouchX, _mTouchY);
    shadowPath2.lineTo(mBezierControl2.dx, mBezierControl2.dy);
    shadowPath2.lineTo(mBezierStart2.dx, mBezierStart2.dy);
    shadowPath2.close();

    canvas.save();
    // 裁剪到翻转区域外
    canvas.clipPath(_buildPath0Difference());
    // 再裁剪到阴影区域
    canvas.clipPath(shadowPath2);

    double leftX2;
    double rightX2;
    LinearGradient frontShadowGradient2;
    if (mIsRtOrLb) {
      leftX2 = mBezierControl2.dy;
      rightX2 = mBezierControl2.dy + _shadowWidth;
      frontShadowGradient2 = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_frontShadowStart, _frontShadowEnd],
      );
    } else {
      leftX2 = mBezierControl2.dy - _shadowWidth;
      rightX2 = mBezierControl2.dy + 1;
      frontShadowGradient2 = const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [_frontShadowStart, _frontShadowEnd],
      );
    }

    final rotateDegrees2 = math.atan2(
          mBezierControl2.dy - _mTouchY,
          mBezierControl2.dx - _mTouchX,
        ) *
        180 /
        math.pi;

    _rotateCanvas(
      canvas,
      rotateDegrees2 * math.pi / 180,
      mBezierControl2.dx,
      mBezierControl2.dy,
    );

    // 对应原项目 Line 419-432：处理 hmg > mMaxLength 的情况
    final temp =
        mBezierControl2.dy < 0
            ? mBezierControl2.dy - viewHeight
            : mBezierControl2.dy;
    final hmg = math.sqrt(
      math.pow(mBezierControl2.dx, 2) + math.pow(temp, 2),
    );

    Rect shadowRect2;
    if (hmg > mMaxLength) {
      shadowRect2 = Rect.fromLTRB(
        mBezierControl2.dx - _shadowWidth - hmg,
        leftX2,
        mBezierControl2.dx + mMaxLength - hmg,
        rightX2,
      );
    } else {
      shadowRect2 = Rect.fromLTRB(
        mBezierControl2.dx - mMaxLength,
        leftX2,
        mBezierControl2.dx,
        rightX2,
      );
    }
    final shadowPaint2 = _frontShadowPaint2
      ..shader = frontShadowGradient2.createShader(shadowRect2);
    canvas.drawRect(shadowRect2, shadowPaint2);
    canvas.restore();
  }

  /// 绘制翻起页背面（对应原项目 Line 273-335）
  ///
  /// 翻起的纸张背面显示镜像+颜色矩阵变换后的内容，
  /// 并在折线处添加渐变阴影，模拟真实纸张效果
  void _drawCurrentBackArea(Canvas canvas, TextPage? page) {
    if (page == null) return;

    // 计算折线阴影宽度（对应原项目 Line 278-282）
    final i = ((mBezierStart1.dx + mBezierControl1.dx) / 2).toInt();
    final f1 = (i - mBezierControl1.dx).abs();
    final i1 = ((mBezierStart2.dy + mBezierControl2.dy) / 2).toInt();
    final f2 = (i1 - mBezierControl2.dy).abs();
    final f3 = math.min(f1, f2);

    // 构建背面区域路径（对应原项目 Line 283-289）
    final backPath = Path();
    backPath.moveTo(mBezierVertex2.dx, mBezierVertex2.dy);
    backPath.lineTo(mBezierVertex1.dx, mBezierVertex1.dy);
    backPath.lineTo(mBezierEnd1.dx, mBezierEnd1.dy);
    backPath.lineTo(_mTouchX, _mTouchY);
    backPath.lineTo(mBezierEnd2.dx, mBezierEnd2.dy);
    backPath.close();

    // 计算折线阴影边界（对应原项目 Line 290-301）
    // 原项目颜色: intArrayOf(0x333333, -0x4fcccccd) = [0x00333333(透明), 0xB0333333(半透明)]
    // LR(LEFT_RIGHT): 透明→半透明 (左→右), RL(RIGHT_LEFT): 半透明→透明 (左→右)
    double folderLeft;
    double folderRight;
    LinearGradient folderShadowGradient;
    if (mIsRtOrLb) {
      folderLeft = mBezierStart1.dx - 1;
      folderRight = mBezierStart1.dx + f3 + 1;
      folderShadowGradient = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [_folderShadowEnd, _folderShadowStart],
      );
    } else {
      folderLeft = mBezierStart1.dx - f3 - 1;
      folderRight = mBezierStart1.dx + 1;
      folderShadowGradient = const LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: [_folderShadowEnd, _folderShadowStart],
      );
    }

    final path0 = _buildPath0();

    canvas.save();
    // 先裁剪到翻转区域内（对应原项目 clipPath(mPath0)）
    canvas.clipPath(path0, doAntiAlias: true);
    // 再裁剪到背面区域（对应原项目 clipPath(mPath1, INTERSECT)）
    canvas.clipPath(backPath, doAntiAlias: true);

    // ---- 绘制背景色（对应原项目 Line 325: canvas.drawColor(ReadBookConfig.bgMeanColor)）----
    // Android 的 drawColor 使用 SRC 模式直接覆盖，Flutter 需使用 BlendMode.src
    // bgMeanColor 默认值为0（透明黑），使用白色作为 fallback
    final bgMeanColor = ReadBookConfig.bgMeanColor;
    final backColor = bgMeanColor != 0
        ? Color(bgMeanColor | 0xFF000000)
        : const Color(0xFFFFFFFF);
    canvas.drawColor(backColor, BlendMode.src);

    // ---- 计算镜像变换矩阵（对应原项目 Line 311-324）----
    final dis = math.sqrt(
      math.pow(mCornerX - mBezierControl1.dx, 2) +
          math.pow(mBezierControl2.dy - mCornerY, 2),
    );
    final f8 = (mCornerX - mBezierControl1.dx) / dis;
    final f9 = (mBezierControl2.dy - mCornerY) / dis;

    // 反射矩阵元素（对应原项目 mMatrixArray）
    final a = 1 - 2 * f9 * f9;
    final b = 2 * f8 * f9;
    final d = 2 * f8 * f9; // 与 b 相同
    final e = 1 - 2 * f8 * f8;

    // 计算平移分量（对应原项目 preTranslate(-cx,-cy) + postTranslate(cx,cy) 的结果）
    // Android: M' = T(cx,cy) * R * T(-cx,-cy)
    // 展开后: tx = cx*(1-a) - b*cy, ty = cy*(1-e) - d*cx
    final cx = mBezierControl1.dx;
    final cy = mBezierControl1.dy;
    final tx = cx * (1 - a) - b * cy;
    final ty = cy * (1 - e) - d * cx;

    // 构建 Flutter 4x4 变换矩阵（列优先顺序）
    // 3x3 Android Matrix:
    // | a  b  tx |
    // | d  e  ty |
    // | 0  0  1  |
    // 映射到 4x4 Flutter Matrix:
    // | a  b  0  tx |
    // | d  e  0  ty |
    // | 0  0  1   0 |
    // | 0  0  0   1 |
    // 列优先: [a, d, 0, 0, b, e, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]
    final matrix = Float64List.fromList([
      a, d, 0, 0, //
      b, e, 0, 0, //
      0, 0, 1, 0, //
      tx, ty, 0, 1,
    ]);

    // ---- 绘制镜像+颜色矩阵变换后的页面内容（对应原项目 Line 326: canvas.drawBitmap(bitmap, mMatrix, mPaint)）----
    // 使用 saveLayer 应用 ColorFilter，然后通过 transform 应用镜像矩阵，再绘制全页内容（含 header/footer）
    // 复用 static final _backColorPaint（ColorFilter 固定不变）
    canvas.save();
    canvas.transform(matrix);
    canvas.saveLayer(null, _backColorPaint);
    drawFullPage(canvas, page);
    canvas.restore();
    canvas.restore();

    // ---- 绘制折线阴影（对应原项目 Line 328-333）----
    canvas.save();
    _rotateCanvas(
      canvas,
      mDegrees * math.pi / 180,
      mBezierStart1.dx,
      mBezierStart1.dy,
    );
    final folderShadowRect = Rect.fromLTRB(
      folderLeft,
      mBezierStart1.dy,
      folderRight,
      mBezierStart1.dy + mMaxLength,
    );
    // 复用 _folderShadowPaint，仅更新 shader（避免每帧创建新 Paint）
    _folderShadowPaint.shader = folderShadowGradient.createShader(folderShadowRect);
    canvas.drawRect(folderShadowRect, _folderShadowPaint);
    canvas.restore();

    canvas.restore();
  }
}
