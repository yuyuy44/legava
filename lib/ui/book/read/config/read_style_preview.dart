/// 可复用的阅读样式预览
///
/// 全屏铺满渲染一页示例文字，按当前阅读配置还原真实阅读页的页眉、标题、
/// 正文、页脚与屏幕边缘的距离，以及字号/字体/行距/颜色效果。
/// 所有显隐与内容均读当前配置，与阅读页保持同源。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../../helpers/config/read_book_config.dart';
import '../../../../helpers/config/read_tip_config.dart';
import '../../../../helpers/ui/display_safety.dart';
import '../../../../view_models/read/page/provider/chapter_provider.dart';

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
    // 与真实阅读页同源：用 instance.config（共享排版开启时取 shareConfig）
    final config = ReadBookConfig.instance.config;
    final sampleText = 'read_style_preview_sample'.getString(context);
    final sampleTitle = 'read_style_preview_title'.getString(context);
    final exampleLabel = 'example'.getString(context);

    final bgInfo = config.curBgDrawable();
    final bgColor = Color(bgInfo.color ?? ReadBookConfig.bgMeanColor);
    final textColor = Color(config.curTextColor());
    final tipColor = ReadTipConfig.tipColor == 0
        ? textColor
        : Color(ReadTipConfig.tipColor);
    final dividerColor = _dividerColor(textColor);
    final tipBoldText = MediaQuery.boldTextOf(context);

    // 与 page_view 完全一致的显隐判定
    final hideStatusBar = ReadBookConfig.instance.hideStatusBar;
    final headerMode = ReadTipConfig.headerMode;
    final showHeader =
        headerMode == 1 || (headerMode != 2 && hideStatusBar);
    final showFooter = ReadTipConfig.footerMode != 1;

    // 字号与真实排版同源：系统 fontScale × 平台缩放（桌面 0.8）
    // 不读 ChapterProvider 运行时字段——设置页弹预览时排版可能未初始化。
    final scale = MediaQuery.textScalerOf(context).scale(1.0) *
        ChapterProvider.platformScaleFactor;
    final fontSize = config.textSize.toDouble() * scale;
    final titleFontSize = (fontSize + config.titleSize * scale).toInt().toDouble();

    final bodyFamily = config.textFont.isEmpty ? null : config.textFont;
    final titleFamily =
        config.titleFont.isEmpty ? bodyFamily : config.titleFont;

    final bodyStyle = TextStyle(
      fontSize: fontSize,
      color: textColor,
      fontWeight: ChapterProvider.textFontWeightOf(config.textBold),
      fontFamily: bodyFamily,
      letterSpacing: config.letterSpacing,
    );
    final titleBaseStyle = TextStyle(
      fontSize: titleFontSize,
      color: config.titleColor == 0 ? textColor : Color(config.titleColor),
      fontWeight: ChapterProvider.titleFontWeightOf(
        config.titleBold,
        config.textBold,
      ),
      fontFamily: titleFamily,
      letterSpacing: config.letterSpacing,
    );

    // 真实排版行高 = 字体默认 preferredLineHeight × 行距系数。
    // TextPainter 先测出不带 height 的默认行高，再换成 TextStyle.height 倍数，
    // 这样预览与排版用的行高完全一致（默认 1.2 × 1.2 ≈ 1.44）。
    final bodyHeight = _lineHeightFactor(
      bodyStyle,
      fontSize,
      config.lineSpacingExtra / 10.0,
    );
    final titleHeight = _lineHeightFactor(
      titleBaseStyle,
      titleFontSize,
      (100 + config.titleLineSpacingExtra.clamp(-20, 30)) / 100.0,
    );
    final textStyle = bodyStyle.copyWith(height: bodyHeight);
    final titleStyle = titleBaseStyle.copyWith(height: titleHeight);

    final statusBarHeight = DisplaySafety.readerStatusBarHeight(
      context,
      showHeader: showHeader,
    );

    return ColoredBox(
      color: bgColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (statusBarHeight > 0) SizedBox(height: statusBarHeight),
          if (showHeader)
            Padding(
              key: const Key('read_style_preview_header'),
              padding: EdgeInsets.fromLTRB(
                config.headerPaddingLeft.toDouble(),
                config.headerPaddingTop.toDouble(),
                config.headerPaddingRight.toDouble(),
                config.headerPaddingBottom.toDouble(),
              ),
              child: _buildTipRow(
                left: ReadTipConfig.tipHeaderLeft,
                middle: ReadTipConfig.tipHeaderMiddle,
                right: ReadTipConfig.tipHeaderRight,
                leftTemplate: config.tipHeaderLeftTemplate,
                middleTemplate: config.tipHeaderMiddleTemplate,
                rightTemplate: config.tipHeaderRightTemplate,
                tipColor: tipColor,
                bold: tipBoldText,
                exampleLabel: exampleLabel,
                sampleTitle: sampleTitle,
              ),
            ),
          if (showHeader && config.showHeaderLine)
            Divider(height: 0.5, thickness: 0.5, color: dividerColor),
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
                          key: const Key('read_style_preview_title'),
                          style: titleStyle,
                          textAlign: _titleAlign(config.titleMode),
                        ),
                      ),
                    Text(
                      sampleText,
                      key: const Key('read_style_preview_body'),
                      style: textStyle,
                      textAlign: TextAlign.justify,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showFooter && config.showFooterLine)
            Divider(height: 0.5, thickness: 0.5, color: dividerColor),
          if (showFooter)
            Padding(
              key: const Key('read_style_preview_footer'),
              padding: EdgeInsets.fromLTRB(
                config.footerPaddingLeft.toDouble(),
                config.footerPaddingTop.toDouble(),
                config.footerPaddingRight.toDouble(),
                config.footerPaddingBottom.toDouble(),
              ),
              child: _buildTipRow(
                left: ReadTipConfig.tipFooterLeft,
                middle: ReadTipConfig.tipFooterMiddle,
                right: ReadTipConfig.tipFooterRight,
                leftTemplate: config.tipFooterLeftTemplate,
                middleTemplate: config.tipFooterMiddleTemplate,
                rightTemplate: config.tipFooterRightTemplate,
                tipColor: tipColor,
                bold: tipBoldText,
                exampleLabel: exampleLabel,
                sampleTitle: sampleTitle,
              ),
            ),
        ],
      ),
    );
  }

  /// 按提示类型渲染一行的左/中/右三栏，与真实阅读页一致。
  /// 用固定示例值代替阅读进度等运行时数据，避免依赖阅读页状态。
  Widget _buildTipRow({
    required int left,
    required int middle,
    required int right,
    required String? leftTemplate,
    required String? middleTemplate,
    required String? rightTemplate,
    required Color tipColor,
    required bool bold,
    required String exampleLabel,
    required String sampleTitle,
  }) {
    return SizedBox(
      height: 20,
      child: Stack(
        children: [
          if (left != ReadTipConfig.none)
            Align(
              alignment: Alignment.centerLeft,
              child: _tipWidget(left, leftTemplate, tipColor, bold, exampleLabel, sampleTitle),
            ),
          if (middle != ReadTipConfig.none)
            Center(
              child: _tipWidget(middle, middleTemplate, tipColor, bold, exampleLabel, sampleTitle),
            ),
          if (right != ReadTipConfig.none)
            Align(
              alignment: Alignment.centerRight,
              child: _tipWidget(right, rightTemplate, tipColor, bold, exampleLabel, sampleTitle),
            ),
        ],
      ),
    );
  }

  Widget _tipWidget(
    int type,
    String? template,
    Color tipColor,
    bool bold,
    String exampleLabel,
    String sampleTitle,
  ) {
    var style = TextStyle(
      fontSize: ReadTipConfig.tipTextSize.toDouble(),
      color: tipColor,
    );
    if (bold) style = style.merge(const TextStyle(fontWeight: FontWeight.bold));

    // 自定义模板优先：只替换示例值，占位符语义与 page_view 一致
    if (template != null && template.isNotEmpty) {
      final resolved = template
          .replaceAll('{书名}', exampleLabel)
          .replaceAll('{章节}', sampleTitle)
          .replaceAll('{时间}', '12:30')
          .replaceAll('{电量}', '80%')
          .replaceAll('{电量图标}', '80%')
          .replaceAll('{电量图标数值}', '80%')
          .replaceAll('{页码}', '1')
          .replaceAll('{总页数}', '100')
          .replaceAll('{阅读进度}', '10%')
          .replaceAll('{章节序号}', '1')
          .replaceAll('{章节总数}', '10')
          .replaceAll('{time}', '12:30')
          .replaceAll('{battery}', '80%')
          .replaceAll('{chapterTitle}', sampleTitle)
          .replaceAll('{page}', '1');
      return Text(resolved, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }

    switch (type) {
      case ReadTipConfig.chapterTitle:
        return Text(sampleTitle, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
      case ReadTipConfig.time:
      case ReadTipConfig.timeBatteryPercentage:
        return Text('12:30', style: style, maxLines: 1);
      case ReadTipConfig.battery:
      case ReadTipConfig.batteryPercentage:
        return Text('80%', style: style, maxLines: 1);
      case ReadTipConfig.timeBattery:
        return Text('12:30 80%', style: style, maxLines: 1);
      case ReadTipConfig.page:
        return Text('1', style: style, maxLines: 1);
      case ReadTipConfig.totalProgress:
      case ReadTipConfig.pageAndTotal:
        return Text('10%', style: style, maxLines: 1);
      case ReadTipConfig.bookName:
        return Text(exampleLabel, style: style, maxLines: 1);
      case ReadTipConfig.totalProgress1:
        return Text('1/10', style: style, maxLines: 1);
      default:
        return const SizedBox.shrink();
    }
  }

  Color _dividerColor(Color textColor) {
    final value = ReadTipConfig.tipDividerColor;
    if (value == -1) return const Color(0x1F000000);
    if (value == 0) return textColor;
    return Color(value);
  }

  /// 测出字体的默认行高，换算成 TextStyle.height 倍数（相对 fontSize）。
  /// 真实排版用 preferredLineHeight × 行距系数推进 y，这里保持同一公式。
  double _lineHeightFactor(TextStyle style, double fontSize, double spacing) {
    final painter = TextPainter(
      text: TextSpan(text: '字', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.preferredLineHeight * spacing / fontSize;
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

}
