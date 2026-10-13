import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/data/entities/bookmark.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_pos.dart';
import 'content_text_view.dart'; // Pair

/// _ContentTextViewState 的公开接口
///
/// `_ContentTextViewState` 是私有类，`PageViewState` 只能经由
/// `contentTextViewKey.currentState` 拿到它。此前所有这些访问都写成
/// `(state as dynamic).xxx()` —— 方法名或属性名写错、甚至成员**根本不存在**
/// 都不会被编译期发现，只在运行时抛 NoSuchMethodError。
///
/// 已有三处是这样暴露出来的：`setAutoPager`、getter `selectedText`、
/// getter `selectStartPos` —— 它们在 `_ContentTextViewState` 上从未实现。
/// 纳入接口后由编译器保证。
abstract class ContentTextViewStateInterface {
  /// 逐视图的文本选择开关（自动翻页期间临时置 false）
  bool get selectAbleOverride;
  set selectAbleOverride(bool value);

  /// 重置滚动位置（对应原项目 Line 204-206）
  void resetPageOffset();

  /// 滚动事件（对应原项目 Line 138-170）
  void scroll(int mOffset);

  /// 取消选择（对应原项目 Line 572-592）
  void cancelSelect({bool clearSearchResult = false});

  /// 单击（对应原项目 Line 233-254）
  bool click(double x, double y);

  /// 长按（对应原项目 Line 211-226）
  void longPress(double x, double y, [void Function(TextPos)? onSelect]);

  /// 选择文字（对应原项目 Line 259-270）
  void selectText(double x, double y, void Function(TextPos) onSelect);

  /// 当前可见页面（对应原项目 Line 426-450）
  TextPage getCurVisiblePage();

  /// 只读命中查询：返回触点下的 TextPos **及其所属页**，没有则 null
  ///
  /// 不能用 selectStartMove 代替：它会拿 textPos 与 selectEnd 比较，无选区时
  /// selectEnd 是 (-1,-1)，任何有效位置都"大于"它，于是永远走 else 分支，
  /// selectStartMoveIndex 不会被调用 —— 表现为单击解析不出位置。
  ///
  /// 必须连页一起返回：TextPos.lineIndex 是**该页内**的行号，用"当前可见页"
  /// 去取会取到别的页上（滚动模式下尤其明显）。
  ({TextPos pos, TextPage page})? textPosAt(double x, double y);

  /// 朗读位置（对应原项目 Line 452-475）
  Pair<int, TextLine>? getReadAloudPos();

  /// 由当前选择创建书签
  Bookmark? createBookmark();

  /// 从当前选区创建标注（对应原项目 menu_highlight），选区无效时返回 null
  ///
  /// [style] 为 null 时样式留空 —— 调用方**必须**先过 HighlightStyles.visible
  /// 兜底，否则划完看不见。
  BookHighlight? createHighlight([HighlightStyle? style]);

  /// 当前选中的文本（对应原项目 Line 500）
  String get selectedText;

  /// 选择起始位置（对应原项目 Line 502）
  TextPos? get selectStartPos;

  /// 移动选择起始位置（对应原项目 ContentTextView Line 480-500）
  void selectStartMoveIndex(TextPos textPos);

  /// 移动选择结束位置（对应原项目 ContentTextView Line 505-524）
  void selectEndMoveIndex(TextPos textPos);

  void selectStartMove(double x, double y);

  void selectEndMove(double x, double y);

  /// 获取选中的文本（对应原项目 Line 594-635）
  String getSelectedText();
}
