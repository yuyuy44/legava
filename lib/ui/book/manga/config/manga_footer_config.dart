/// 漫画底部信息配置 - 对应原项目 MangaFooterConfig.kt
///
/// 实现功能：
/// - 章节标签显示控制
/// - 章节名称显示控制
/// - 页码显示控制
/// - 进度比例显示控制
/// - 底部对齐方式
/// - 底部栏显示/隐藏
class MangaFooterConfig {
  /// 隐藏章节标签
  bool hideChapterLabel;

  /// 隐藏章节号（如 1/10）
  bool hideChapter;

  /// 隐藏章节名称
  bool hideChapterName;

  /// 隐藏页码标签
  bool hidePageNumberLabel;

  /// 隐藏页码
  bool hidePageNumber;

  /// 隐藏进度比例标签
  bool hideProgressRatioLabel;

  /// 隐藏进度比例
  bool hideProgressRatio;

  /// 底部对齐方式（0=居左, 1=居中）
  int footerOrientation;

  /// 隐藏底部栏
  bool hideFooter;

  MangaFooterConfig({
    this.hideChapterLabel = false,
    this.hideChapter = false,
    this.hideChapterName = false,
    this.hidePageNumberLabel = false,
    this.hidePageNumber = false,
    this.hideProgressRatioLabel = false,
    this.hideProgressRatio = false,
    this.footerOrientation = 0, // ALIGN_LEFT
    this.hideFooter = false,
  });

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'hideChapterLabel': hideChapterLabel,
      'hideChapter': hideChapter,
      'hideChapterName': hideChapterName,
      'hidePageNumberLabel': hidePageNumberLabel,
      'hidePageNumber': hidePageNumber,
      'hideProgressRatioLabel': hideProgressRatioLabel,
      'hideProgressRatio': hideProgressRatio,
      'footerOrientation': footerOrientation,
      'hideFooter': hideFooter,
    };
  }

  /// 从 JSON 创建
  factory MangaFooterConfig.fromJson(Map<String, dynamic> json) {
    return MangaFooterConfig(
      hideChapterLabel: json['hideChapterLabel'] ?? false,
      hideChapter: json['hideChapter'] ?? false,
      hideChapterName: json['hideChapterName'] ?? false,
      hidePageNumberLabel: json['hidePageNumberLabel'] ?? false,
      hidePageNumber: json['hidePageNumber'] ?? false,
      hideProgressRatioLabel: json['hideProgressRatioLabel'] ?? false,
      hideProgressRatio: json['hideProgressRatio'] ?? false,
      footerOrientation: json['footerOrientation'] ?? 0,
      hideFooter: json['hideFooter'] ?? false,
    );
  }
}
