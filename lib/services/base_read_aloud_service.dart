/// 基础朗读控制器
/// 
/// 对应原项目: service/BaseReadAloudService.kt
/// 
/// 注意: 这是业务逻辑基类，提取了与原Android Service无关的通用功能。
/// Android特定的功能（音频焦点、通知栏、媒体会话等）需要通过Platform Channel或具体服务实现。
library;

import 'dart:async';

/// 朗读状态枚举
enum ReadAloudStatus {
  /// 停止
  stopped,
  
  /// 播放中
  playing,
  
  /// 暂停
  paused,
}

/// 基础朗读控制器抽象类
/// 
/// 提供通用的朗读控制逻辑，包括：
/// - 定时器管理
/// - 章节/段落导航
/// - 状态管理
/// 
/// 子类需要实现平台特定的功能（音频播放、TTS等）
abstract class BaseReadAloudController {
  // ==================== 状态属性 ====================
  
  /// 服务是否运行
  bool isRun = false;
  
  /// 是否暂停
  bool pause = true;
  
  /// 定时剩余分钟数
  int timeMinute = 0;
  
  /// 当前朗读状态
  ReadAloudStatus get status {
    if (!isRun) return ReadAloudStatus.stopped;
    return pause ? ReadAloudStatus.paused : ReadAloudStatus.playing;
  }
  
  /// 是否正在播放
  bool get isPlaying => isRun && !pause;
  
  // ==================== 抽象方法（子类必须实现） ====================
  
  /// 停止播放
  Future<void> playStop();
  
  /// 更新语速
  /// 
  /// [reset] 是否重置为默认值
  Future<void> upSpeechRate({bool reset = false});
  
  /// 播放
  Future<void> play();
  
  /// 暂停朗读
  /// 
  /// [abandonFocus] 是否放弃音频焦点
  Future<void> pauseReadAloud({bool abandonFocus = true});
  
  /// 恢复朗读
  Future<void> resumeReadAloud();
  
  // ==================== 定时器管理 ====================
  
  Timer? _timer;
  
  /// 设置定时器（分钟）
  void setTimer(int minute) {
    timeMinute = minute;
    _restartTimer();
    _notifyTimerChanged();
  }
  
  /// 增加定时器（每次+10分钟，最大180分钟）
  void addTimer() {
    if (timeMinute >= 180) {
      timeMinute = 0;
    } else {
      timeMinute += 10;
      if (timeMinute > 180) {
        timeMinute = 180;
      }
    }
    _restartTimer();
    _notifyTimerChanged();
  }
  
  /// 重启定时器
  void _restartTimer() {
    _timer?.cancel();
    
    if (timeMinute > 0) {
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!pause) {
          timeMinute--;
          _notifyTimerChanged();
          
          if (timeMinute <= 0) {
            _onTimerExpired();
          }
        }
      });
    }
  }
  
  /// 定时器到期处理
  void _onTimerExpired() {
    _timer?.cancel();
    pauseReadAloud();
    _notifyTimerExpired();
  }
  
  /// 通知定时器变化（子类可重写）
  void _notifyTimerChanged() {
    // 子类可以重写此方法来更新UI或发送事件
  }
  
  /// 通知定时器到期（子类可重写）
  void _notifyTimerExpired() {
    // 子类可以重写此方法来显示提示或执行其他操作
  }
  
  // ==================== 章节/段落导航 ====================
  
  /// 上一章
  Future<void> prevChapter();
  
  /// 下一章
  Future<void> nextChapter();
  
  /// 上一段
  Future<void> prevParagraph() async {
    await playStop();
    // 具体的段落导航逻辑由子类实现
    await play();
  }
  
  /// 下一段
  Future<void> nextParagraph() async {
    await playStop();
    // 具体的段落导航逻辑由子类实现
    await play();
  }
  
  // ==================== 生命周期管理 ====================
  
  /// 初始化
  Future<void> initialize() async {
    isRun = true;
    pause = false;
    await _onInitialize();
  }
  
  /// 销毁
  Future<void> dispose() async {
    _timer?.cancel();
    isRun = false;
    pause = true;
    await playStop();
    await _onDispose();
  }
  
  /// 初始化回调（子类可重写）
  Future<void> _onInitialize() async {
    // 子类可以重写此方法进行初始化
  }
  
  /// 销毁回调（子类可重写）
  Future<void> _onDispose() async {
    // 子类可以重写此方法进行清理
  }
  
  // ==================== 工具方法 ====================
  
  /// 获取定时器显示文本
  String get timerDisplayText {
    if (timeMinute <= 0) {
      return '';
    }
    return '$timeMinute分钟';
  }
  
  /// 获取状态显示文本
  String getStatusText() {
    switch (status) {
      case ReadAloudStatus.stopped:
        return '已停止';
      case ReadAloudStatus.paused:
        return '已暂停';
      case ReadAloudStatus.playing:
        return timeMinute > 0 
            ? '朗读中 ($timerDisplayText)'
            : '朗读中';
    }
  }
}
