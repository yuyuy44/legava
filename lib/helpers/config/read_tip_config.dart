/// 阅读提示配置 - 对应原项目的 help/config/ReadTipConfig.kt
///
/// 功能：
/// - 阅读界面顶部/底部提示信息配置
/// - 提示类型常量定义
/// - 显示模式配置
library;

import 'read_book_config.dart';

/// 阅读提示配置类
class ReadTipConfig {
  // ==================== 提示类型常量 ====================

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
  static const Map<int, String> tipNames = {
    none: '无',
    bookName: '书名',
    chapterTitle: '章节标题',
    time: '时间',
    battery: '电池',
    batteryPercentage: '电池百分比',
    page: '页码',
    totalProgress: '总进度',
    totalProgress1: '总进度(1)',
    pageAndTotal: '页码/总页数',
    timeBattery: '时间+电池',
    timeBatteryPercentage: '时间+电池%',
  };

  /// 提示颜色名称
  static const List<String> tipColorNames = [
    '默认',
    '红色',
    '绿色',
    '蓝色',
    '黄色',
    '紫色',
    '橙色',
    '青色',
  ];

  /// 分隔线颜色名称
  static const List<String> tipDividerColorNames = ['默认', '透明', '灰色', '白色'];

  // ==================== 顶部提示配置 ====================

  /// 顶部左侧提示类型
  static int get tipHeaderLeft => ReadBookConfig.instance.tipHeaderLeft;
  static set tipHeaderLeft(int value) {
    ReadBookConfig.instance.tipHeaderLeft = value;
  }

  /// 顶部中间提示类型
  static int get tipHeaderMiddle => ReadBookConfig.instance.tipHeaderMiddle;
  static set tipHeaderMiddle(int value) {
    ReadBookConfig.instance.tipHeaderMiddle = value;
  }

  /// 顶部右侧提示类型
  static int get tipHeaderRight => ReadBookConfig.instance.tipHeaderRight;
  static set tipHeaderRight(int value) {
    ReadBookConfig.instance.tipHeaderRight = value;
  }

  // ==================== 底部提示配置 ====================

  /// 底部左侧提示类型
  static int get tipFooterLeft => ReadBookConfig.instance.tipFooterLeft;
  static set tipFooterLeft(int value) {
    ReadBookConfig.instance.tipFooterLeft = value;
  }

  /// 底部中间提示类型
  static int get tipFooterMiddle => ReadBookConfig.instance.tipFooterMiddle;
  static set tipFooterMiddle(int value) {
    ReadBookConfig.instance.tipFooterMiddle = value;
  }

  /// 底部右侧提示类型
  static int get tipFooterRight => ReadBookConfig.instance.tipFooterRight;
  static set tipFooterRight(int value) {
    ReadBookConfig.instance.tipFooterRight = value;
  }

  // ==================== 显示模式配置 ====================

  /// 顶部显示模式
  /// 0: 状态栏显示时隐藏
  /// 1: 始终显示
  /// 2: 始终隐藏
  static int get headerMode => ReadBookConfig.instance.headerMode;
  static set headerMode(int value) {
    ReadBookConfig.instance.headerMode = value;
  }

  /// 底部显示模式
  /// 0: 始终显示
  /// 1: 始终隐藏
  static int get footerMode => ReadBookConfig.instance.footerMode;
  static set footerMode(int value) {
    ReadBookConfig.instance.footerMode = value;
  }

  // ==================== 颜色配置 ====================

  /// 提示文字颜色
  static int get tipColor => ReadBookConfig.instance.tipColor;
  static set tipColor(int value) {
    ReadBookConfig.instance.tipColor = value;
  }

  /// 分隔线颜色
  static int get tipDividerColor => ReadBookConfig.instance.tipDividerColor;
  static set tipDividerColor(int value) {
    ReadBookConfig.instance.tipDividerColor = value;
  }

  // ==================== 显示模式映射 ====================

  /// 获取顶部显示模式映射
  ///
  /// 返回: {模式值: 模式名称}
  static Map<int, String> getHeaderModes() {
    return {0: '状态栏显示时隐藏', 1: '显示', 2: '隐藏'};
  }

  /// 获取底部显示模式映射
  ///
  /// 返回: {模式值: 模式名称}
  static Map<int, String> getFooterModes() {
    return {0: '显示', 1: '隐藏'};
  }
}
