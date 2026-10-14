import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/read/page/view/content_text_view.dart'
    show hasHighlightableContent;

/// 选区"是否有可标注内容"的判定
///
/// 直接测 [hasHighlightableContent] —— 也就是 createHighlight 在用的那个函数，
/// 而不是另写一套等价逻辑。此前 fillShape 漏接 UI 就是因为测试用了自己的
/// 代码，界面坏了照样全绿。
void main() {
  test('全角空格「　」算有内容（段首缩进可以划线）', () {
    // 段首缩进常是原文里真实存在的全角空格 U+3000。
    // String.trim() 会剔除所有 Unicode 空白、它正在其中，所以不能用 trim()。
    const ideographicSpace = '　';

    // 先证明 trim() 确实会误判 —— 这正是之前"段首缩进划不了线"的原因
    expect(ideographicSpace.trim(), isEmpty,
        reason: 'trim() 会剔掉全角空格，正因如此不能拿它判空');

    expect(hasHighlightableContent(ideographicSpace), isTrue,
        reason: '全角空格是真实原文，选中它应当可标注');
  });

  test('段首缩进 + 正文 算有内容', () {
    expect(hasHighlightableContent('　这是正文'), isTrue);
  });

  test('普通半角空格也算有内容', () {
    expect(hasHighlightableContent('   '), isTrue);
  });

  test('只有换行符的选区算无内容', () {
    // 对应原项目 Line 965-966：只有换行符的选区没有可标注内容
    expect(hasHighlightableContent('\n'), isFalse);
    expect(hasHighlightableContent('\n\r'), isFalse);
  });

  test('空串算无内容', () {
    expect(hasHighlightableContent(''), isFalse);
  });
}
