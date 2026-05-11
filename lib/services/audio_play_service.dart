/// 音频播放服务 - 对应原 Android 项目的 service/AudioPlayService.kt
///
/// 负责音频文件的播放控制
library;

import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';

/// 音频播放状态
enum AudioStatus {
  idle,       // 空闲
  loading,    // 加载中
  playing,    // 播放中
  paused,     // 已暂停
  stopped,    // 已停止
  error,      // 错误
}

/// 音频配置
class AudioConfig {
  /// 音量 (0.0 - 1.0)
  final double volume;
  
  /// 播放速度 (0.5 - 2.0)
  final double speed;
  
  /// 是否自动播放
  final bool autoPlay;
  
  /// 循环模式
  final LoopMode loopMode;

  const AudioConfig({
    this.volume = 1.0,
    this.speed = 1.0,
    this.autoPlay = false,
    this.loopMode = LoopMode.off,
  });

  AudioConfig copyWith({
    double? volume,
    double? speed,
    bool? autoPlay,
    LoopMode? loopMode,
  }) {
    return AudioConfig(
      volume: volume ?? this.volume,
      speed: speed ?? this.speed,
      autoPlay: autoPlay ?? this.autoPlay,
      loopMode: loopMode ?? this.loopMode,
    );
  }
}

/// 音频播放服务
class AudioPlayService {
  static final AudioPlayService _instance = AudioPlayService._internal();
  factory AudioPlayService() => _instance;
  AudioPlayService._internal();

  late AudioPlayer _player;
  
  AudioStatus _status = AudioStatus.idle;
  AudioConfig _config = const AudioConfig();
  
  String? _currentUrl;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  /// 当前状态
  AudioStatus get status => _status;
  
  /// 当前配置
  AudioConfig get config => _config;
  
  /// 当前URL
  String? get currentUrl => _currentUrl;
  
  /// 总时长
  Duration get duration => _duration;
  
  /// 当前位置
  Duration get position => _position;
  
  /// 进度百分比
  double get progressPercent {
    if (_duration.inMilliseconds == 0) return 0.0;
    return _position.inMilliseconds / _duration.inMilliseconds * 100;
  }

  /// 初始化
  Future<void> initialize() async {
    _player = AudioPlayer();
    
    // 配置音频会话
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());

    // 监听状态变化
    _player.playerStateStream.listen((state) {
      if (state.playing) {
        _status = AudioStatus.playing;
      } else if (state.processingState == ProcessingState.completed) {
        _status = AudioStatus.stopped;
      } else {
        _status = AudioStatus.paused;
      }
    });

    // 监听位置变化
    _player.positionStream.listen((position) {
      _position = position;
    });

    // 监听时长变化
    _player.durationStream.listen((duration) {
      _duration = duration ?? Duration.zero;
    });

    // 监听错误
    _player.playbackEventStream.listen(
      (event) {},
      onError: (Object e, StackTrace stackTrace) {
        _status = AudioStatus.error;
      },
    );
  }

  /// 更新配置
  Future<void> updateConfig(AudioConfig config) async {
    _config = config;
    await _player.setVolume(config.volume);
    await _player.setSpeed(config.speed);
    await _player.setLoopMode(config.loopMode);
  }

  /// 播放音频
  Future<void> play(String url, {bool autoPlay = true}) async {
    try {
      _status = AudioStatus.loading;
      _currentUrl = url;
      
      await _player.setUrl(url);
      
      if (autoPlay || _config.autoPlay) {
        await _player.play();
      }
      
      _status = autoPlay ? AudioStatus.playing : AudioStatus.paused;
    } catch (e) {
      _status = AudioStatus.error;
      throw Exception('播放失败: $e');
    }
  }

  /// 暂停
  Future<void> pause() async {
    if (_status == AudioStatus.playing) {
      await _player.pause();
      _status = AudioStatus.paused;
    }
  }

  /// 继续
  Future<void> resume() async {
    if (_status == AudioStatus.paused) {
      await _player.play();
      _status = AudioStatus.playing;
    }
  }

  /// 停止
  Future<void> stop() async {
    await _player.stop();
    _status = AudioStatus.stopped;
    _position = Duration.zero;
  }

  /// 跳转到指定位置
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _position = position;
  }

  /// 快进（秒）
  Future<void> forward(int seconds) async {
    final newPosition = _position + Duration(seconds: seconds);
    await seek(newPosition > _duration ? _duration : newPosition);
  }

  /// 快退（秒）
  Future<void> rewind(int seconds) async {
    final newPosition = _position - Duration(seconds: seconds);
    await seek(newPosition < Duration.zero ? Duration.zero : newPosition);
  }

  /// 调整音量
  Future<void> setVolume(double volume) async {
    _config = _config.copyWith(volume: volume);
    await _player.setVolume(volume);
  }

  /// 调整速度
  Future<void> setSpeed(double speed) async {
    _config = _config.copyWith(speed: speed);
    await _player.setSpeed(speed);
  }

  /// 设置循环模式
  Future<void> setLoopMode(LoopMode mode) async {
    _config = _config.copyWith(loopMode: mode);
    await _player.setLoopMode(mode);
  }

  /// 获取当前播放状态
  PlayerState getPlayerState() {
    return _player.playerState;
  }

  /// 释放资源
  Future<void> dispose() async {
    await _player.dispose();
  }
}

/// 全局音频播放服务实例
final audioService = AudioPlayService();
