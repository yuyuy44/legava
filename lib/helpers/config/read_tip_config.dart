/// 阅读提示配置 - 对应原项目的 help/config/ReadTipConfig.kt
///
/// 功能：
/// - 阅读界面顶部/底部提示信息配置
/// - 提示类型常量定义
/// - 显示模式配置
library;

import 'read_book_config.dart';
import '../../utils/app_i18n.dart';

/// 阅读提示配置类
class ReadTipConfig {
  // ==================== 提示类型常量 ====================

  /// 提示字号范围（对应上游 ReadTipConfig.min/maxTextSize）
  static const int minTextSize = 5;
  static const int maxTextSize = 50;

  /// 无提示
  static const int none = 0;

  /// 章节标题
  static const int chapterTitle = 1;

  /// 时间
  static const int time = 2;

  /// 电池图标
  static const int battery = 3;

  /// 电池百分比
  static const int batteryPercentage = 10;

  /// 页码
  static const int page = 4;

  /// 总进度
  static const int totalProgress = 5;

  /// 页码和总页数
  static const int pageAndTotal = 6;

  /// 书名
  static const int bookName = 7;

  /// 时间和电池
  static const int timeBattery = 8;

  /// 时间和电池百分比
  static const int timeBatteryPercentage = 9;

  /// 总进度（另一种格式）
  static const int totalProgress1 = 11;

  // ==================== 提示类型列表 ====================

  /// 所有可用的提示类型值
  static const List<int> tipValues = [
    none,
    bookName,
    chapterTitle,
    time,
    battery,
    batteryPercentage,
    page,
    totalProgress,
    totalProgress1,
    pageAndTotal,
    timeBattery,
    timeBatteryPercentage,
  ];

  /// 提示类型名称映射
  /// 对应原项目 arrays.xml 中 read_tip 数组（中文资源 values-zh/arrays.xml）
  /// 注意: 原项目为 List String 与 tipValues 平行索引，此处用 Map 便于按值查找
  static Map<int, String> get tipNames => {
        none: AppI18n.t('none_value'),
        bookName: AppI18n.t('book_name'),
        chapterTitle: AppI18n.t('title'),
        time: AppI18n.t('tip_time'),
        battery: AppI18n.t('tip_battery'),
        batteryPercentage: AppI18n.t('tip_battery_percentage'),
        page: AppI18n.t('tip_page'),
        totalProgress: AppI18n.t('tip_total_progress'),
        totalProgress1: AppI18n.t('tip_total_progress_format'),
        pageAndTotal: AppI18n.t('tip_page_and_progress'),
        timeBattery: AppI18n.t('tip_time_battery'),
        timeBatteryPercentage: AppI18n.t('tip_time_battery_percentage'),
      };

  /// 提示颜色名称
  /// 对应原项目 arrays.xml 中 tip_color 数组（中文资源 values-zh/arrays.xml）
  /// 0: 跟随内容颜色, 1: 自定义颜色
  static List<String> get tipColorNames => [
        AppI18n.t('tip_follow_content'),
        AppI18n.t('custom_label'),
      ];

  /// 分隔线颜色名称
  /// 对应原项目 arrays.xml 中 tip_divider_color 数组（中文资源 values-zh/arrays.xml）
  /// 0: 默认, 1: 跟随内容, 2: 自定义
  static List<String> get tipDividerColorNames => [
        AppI18n.t('text_default'),
        AppI18n.t('tip_follow_content'),
        AppI18n.t('custom_label'),
      ];

  // ==================== 顶部提示配置 ====================
  // 对应原项目 ReadTipConfig.kt: 所有属性委托给 ReadBookConfig.config（感知 shareLayout）

  /// 顶部左侧提示类型
  static int get tipHeaderLeft => ReadBookConfig.instance.config.tipHeaderLeft;
  static set tipHeaderLeft(int value) {
    ReadBookConfig.instance.config.tipHeaderLeft = value;
  }

  /// 顶部中间提示类型
  static int get tipHeaderMiddle =>
      ReadBookConfig.instance.config.tipHeaderMiddle;
  static set tipHeaderMiddle(int value) {
    ReadBookConfig.instance.config.tipHeaderMiddle = value;
  }

  /// 顶部右侧提示类型
  static int get tipHeaderRight =>
      ReadBookConfig.instance.config.tipHeaderRight;
  static set tipHeaderRight(int value) {
    ReadBookConfig.instance.config.tipHeaderRight = value;
  }

  // ==================== 底部提示配置 ====================

  /// 底部左侧提示类型
  static int get tipFooterLeft => ReadBookConfig.instance.config.tipFooterLeft;
  static set tipFooterLeft(int value) {
    ReadBookConfig.instance.config.tipFooterLeft = value;
  }

  /// 底部中间提示类型
  static int get tipFooterMiddle =>
      ReadBookConfig.instance.config.tipFooterMiddle;
  static set tipFooterMiddle(int value) {
    ReadBookConfig.instance.config.tipFooterMiddle = value;
  }

  /// 底部右侧提示类型
  static int get tipFooterRight =>
      ReadBookConfig.instance.config.tipFooterRight;
  static set tipFooterRight(int value) {
    ReadBookConfig.instance.config.tipFooterRight = value;
  }

  // ==================== 显示模式配置 ====================

  /// 顶部显示模式
  /// 0: 状态栏显示时隐藏
  /// 1: 始终显示
  /// 2: 始终隐藏
  static int get headerMode => ReadBookConfig.instance.config.headerMode;
  static set headerMode(int value) {
    ReadBookConfig.instance.config.headerMode = value;
  }

  /// 底部显示模式
  /// 0: 始终显示
  /// 1: 始终隐藏
  static int get footerMode => ReadBookConfig.instance.config.footerMode;
  static set footerMode(int value) {
    ReadBookConfig.instance.config.footerMode = value;
  }

  // ==================== 颜色配置 ====================

  /// 提示文字颜色
  /// 页眉页脚提示字号（带 clamp，对应上游 ReadTipConfig.tipTextSize）
  static int get tipTextSize => ReadBookConfig.instance.config.tipTextSize
      .clamp(minTextSize, maxTextSize);
  static set tipTextSize(int value) {
    ReadBookConfig.instance.config.tipTextSize = value.clamp(
      minTextSize,
      maxTextSize,
    );
  }

  static int get tipColor => ReadBookConfig.instance.config.tipColor;
  static set tipColor(int value) {
    ReadBookConfig.instance.config.tipColor = value;
  }

  /// 分隔线颜色
  static int get tipDividerColor =>
      ReadBookConfig.instance.config.tipDividerColor;
  static set tipDividerColor(int value) {
    ReadBookConfig.instance.config.tipDividerColor = value;
  }

  // ==================== 显示模式映射 ====================

  /// 获取顶部显示模式映射
  ///
  /// 返回: {模式值: 模式名称}
  static Map<int, String> getHeaderModes() {
    return {
      0: AppI18n.t('hide_when_status_bar_show'),
      1: AppI18n.t('show'),
      2: AppI18n.t('hide'),
    };
  }

  /// 获取底部显示模式映射
  ///
  /// 返回: {模式值: 模式名称}
  static Map<int, String> getFooterModes() {
    return {0: AppI18n.t('show'), 1: AppI18n.t('hide')};
  }
}
