/// 可复用的阅读样式预览
///
/// 全屏铺满渲染一页示例文字，按当前 [ReadBookConfig.durConfig] 展示页眉、
/// 标题、正文、页脚与屏幕边缘的真实距离，以及字号/字体/行距/颜色效果。
/// 样式/布局设置页均可调用 [showReadStylePreview] 弹出预览。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../../helpers/config/read_book_config.dart';
import '../../../../helpers/ui/display_safety.dart';

/// 弹出阅读样式预览对话框
Future<void> showReadStylePreview(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const ReadStylePreviewDialog(),
  );
}

/// 阅读样式预览对话框：全屏铺满，仅右上角悬浮关闭按钮
class ReadStylePreviewDialog extends StatelessWidget {
  const ReadStylePreviewDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          const Positioned.fill(child: ReadStylePreview()),
          Positioned(
            right: 8,
            top: 8,
            child: CircleAvatar(
              backgroundColor: Colors.black54,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                tooltip: 'close'.getString(context),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 阅读样式预览视图（可独立嵌入设置页）
class ReadStylePreview extends StatelessWidget {
  const ReadStylePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final config = ReadBookConfig.durConfig;
    final sampleText = 'read_style_preview_sample'.getString(context);
    final sampleTitle = 'read_style_preview_title'.getString(context);
    final exampleLabel = 'example'.getString(context);

    // 背景：优先用当前背景色，图片背景时退回平均色（预览只示意配色）
    final bgInfo = config.curBgDrawable();
    final bgColor = Color(bgInfo.color ?? ReadBookConfig.bgMeanColor);
    final textColor = Color(config.curTextColor());

    final fontSize = config.textSize.toDouble();
    final lineHeight = fontSize + config.lineSpacingExtra / 10.0;
    final fontWeight = _fontWeightOf(config.textBold);
    final fontFamily = config.textFont.isEmpty ? null : config.textFont;

    final textStyle = TextStyle(
      fontSize: fontSize,
      color: textColor,
      fontWeight: fontWeight,
      fontFamily: fontFamily,
      letterSpacing: config.letterSpacing,
      height: lineHeight / fontSize,
    );

    // 标题样式：字号/字重/字体/对齐/上下间距均跟随配置
    final titleSize = fontSize + config.titleSize;
    final titleStyle = TextStyle(
      fontSize: titleSize.toDouble(),
      color: textColor,
      fontWeight: _fontWeightOf(config.titleBold == -1 ? config.textBold : config.titleBold),
      fontFamily: config.titleFont.isEmpty ? fontFamily : config.titleFont,
      letterSpacing: config.letterSpacing,
      height: (titleSize + config.titleLineSpacingExtra / 10.0) / titleSize,
    );
    final titleAlign = _titleAlign(config.titleMode);

    // 状态栏占位：与真实阅读页同源，才能看到页眉与屏幕顶端的真实距离
    final statusBarHeight = DisplaySafety.readerStatusBarHeight(
      context,
      showHeader: true,
    );

    return ColoredBox(
      color: bgColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (statusBarHeight > 0) SizedBox(height: statusBarHeight),
          // 页眉（总是显示，才能直观看到页眉边距配置）
          Container(
            padding: EdgeInsets.fromLTRB(
              config.headerPaddingLeft.toDouble(),
              config.headerPaddingTop.toDouble(),
              config.headerPaddingRight.toDouble(),
              config.headerPaddingBottom.toDouble(),
            ),
            decoration: config.showHeaderLine
                ? BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: textColor.withValues(alpha: 0.4),
                        width: 0.5,
                      ),
                    ),
                  )
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('12:30', style: _tipStyle(textColor)),
                Text(exampleLabel, style: _tipStyle(textColor)),
              ],
            ),
          ),
          // 正文（含章节标题）
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                config.paddingLeft.toDouble(),
                config.paddingTop.toDouble(),
                config.paddingRight.toDouble(),
                config.paddingBottom.toDouble(),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (config.titleMode != 2)
                      Padding(
                        padding: EdgeInsets.only(
                          top: config.titleTopSpacing.toDouble(),
                          bottom: config.titleBottomSpacing.toDouble(),
                        ),
                        child: Text(
                          sampleTitle,
                          style: titleStyle,
                          textAlign: titleAlign,
                        ),
                      ),
                    Text(
                      sampleText,
                      style: textStyle,
                      textAlign: TextAlign.justify,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 页脚（总是显示，才能直观看到页脚边距配置）
          Container(
            padding: EdgeInsets.fromLTRB(
              config.footerPaddingLeft.toDouble(),
              config.footerPaddingTop.toDouble(),
              config.footerPaddingRight.toDouble(),
              config.footerPaddingBottom.toDouble(),
            ),
            decoration: config.showFooterLine
                ? BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: textColor.withValues(alpha: 0.4),
                        width: 0.5,
                      ),
                    ),
                  )
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(exampleLabel, style: _tipStyle(textColor)),
                Text('1 / 100', style: _tipStyle(textColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextAlign _titleAlign(int mode) {
    switch (mode) {
      case 1:
        return TextAlign.center;
      case 3:
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
  }

  TextStyle _tipStyle(Color textColor) {
    return TextStyle(
      fontSize: ReadBookConfig.instance.tipTextSize.toDouble(),
      color: textColor.withValues(alpha: 0.7),
    );
  }

  FontWeight _fontWeightOf(int bold) {
    switch (bold) {
      case 1:
        return FontWeight.bold;
      case 2:
        return FontWeight.w200;
      default:
        return FontWeight.normal;
    }
  }
}
