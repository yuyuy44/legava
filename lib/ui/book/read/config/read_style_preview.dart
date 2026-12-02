/// 可复用的阅读样式预览
///
/// 按当前 [ReadBookConfig.durConfig] 渲染一页示例文字，直观展示边距、
/// 字号、字体、行距、颜色等配置效果。样式/布局设置页均可调用
/// [showReadStylePreview] 弹出预览。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../../helpers/config/read_book_config.dart';

/// 示例正文：固定文本，用于展示排版效果，无需本地化
const String _kSampleText =
    '夜色渐深，窗外的灯火一盏盏亮起。他翻开书页，墨香扑面而来。'
    '那些藏在字里行间的故事，仿佛在静谧中缓缓展开。\n'
    '　　\'读书百遍，其义自见。\' 每一次重读，都会有新的感悟。'
    '文字是沉默的挚友，陪伴人们度过无数个安静的夜晚。';

/// 弹出阅读样式预览对话框
Future<void> showReadStylePreview(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const ReadStylePreviewDialog(),
  );
}

/// 阅读样式预览对话框
class ReadStylePreviewDialog extends StatelessWidget {
  const ReadStylePreviewDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text('read_style_preview'.getString(context)),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: const ReadStylePreview(),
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

    return ColoredBox(
      color: bgColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                  Text('示例章节', style: _tipStyle(textColor)),
                ],
              ),
            ),
            // 正文
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  config.paddingLeft.toDouble(),
                  config.paddingTop.toDouble(),
                  config.paddingRight.toDouble(),
                  config.paddingBottom.toDouble(),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _kSampleText,
                    style: textStyle,
                    textAlign: TextAlign.justify,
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
                  Text('示例书名', style: _tipStyle(textColor)),
                  Text('1 / 100', style: _tipStyle(textColor)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
