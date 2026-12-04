package xy.legava.reader

import android.annotation.SuppressLint
import android.app.PictureInPictureParams
import android.content.BroadcastReceiver
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Rational
import android.view.Display
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.legava.flutter/platform"
    private val SCREEN_EVENT_CHANNEL = "com.legava.flutter/screen_status"
    private val CLIPBOARD_CHANNEL = "legava/clipboard"
    private val CLIPBOARD_EVENT_CHANNEL = "legava/clipboard/events"
    private val PIP_CHANNEL = "legava/pip"
    private val PIP_EVENT_CHANNEL = "legava/pip/events"
    private val SAF_CHANNEL = "com.legava.app/saf"
    private val SHARE_CHANNEL = "legava/share_receive"
    private val SHARE_EVENT_CHANNEL = "legava/share_receive/events"

    /// 外部应用分享进来的文件 URI（content://），等 Dart 侧取走
    private val pendingSharedUris = mutableListOf<String>()
    private var shareEventSink: EventChannel.EventSink? = null

    /// 剪贴板变化计数（任何应用写入剪贴板都会 +1）
    private var clipboardChangeCount = 0
    private var clipboardWatcher: ClipboardManager.OnPrimaryClipChangedListener? = null
    private var clipboardEventSink: EventChannel.EventSink? = null
    private var pipEventSink: EventChannel.EventSink? = null

    /**
     * 复用 audio_service 的共享 FlutterEngine。
     *
     * audio_service 在 onAttachedToActivity 时会校验当前 binaryMessenger
     * 是否就是 AudioServicePlugin.getFlutterEngine() 返回的 DartExecutor：
     *   wrongEngineDetected = (binaryMessenger != sharedEngine.dartExecutor)
     * 若 MainActivity 沿用默认行为自建 engine，两者不同，随后
     * AudioService.init() 会抛出
     *   "The Activity class declared in your AndroidManifest.xml is wrong
     *    or has not provided the correct FlutterEngine..."。
     *
     * 因此这里必须返回插件缓存的那个 engine（id: audio_service_engine）。
     * 注意：返回共享 engine 后 configureFlutterEngine() 仍会被调用，
     * 下方 MethodChannel / EventChannel 的注册不受影响。
     */
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        AudioServicePlugin.getFlutterEngine(context)

    /**
     * 共享 engine 由 AudioServicePlugin 管理，不应随 Activity 销毁，
     * 否则退到后台再回来时后台音频会失效。
     */
    override fun shouldDestroyEngineWithHost(): Boolean = false

    private var screenReceiver: BroadcastReceiver? = null
    private var screenEventSink: EventChannel.EventSink? = null

    /// 应用已运行时收到分享：Activity 复用时走 onNewIntent
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleSharedIntent(intent)
    }

    /// 从 Intent 提取 ACTION_SEND / SEND_MULTIPLE 携带的文件 URI
    private fun handleSharedIntent(intent: Intent?) {
        if (intent == null) return
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
        val uris = mutableListOf<String>()
        if (action == Intent.ACTION_SEND) {
            intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.add(it.toString()) }
        } else {
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.forEach {
                uris.add(it.toString())
            }
        }
        if (uris.isEmpty()) return
        pendingSharedUris.addAll(uris)
        shareEventSink?.success(pendingSharedUris.size)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 外部文件分享接收：原生只缓存 URI，Dart 侧主动取走并弹接收窗口
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPendingSharedFiles" -> {
                        val files = pendingSharedUris.toList()
                        pendingSharedUris.clear()
                        result.success(files)
                    }
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    shareEventSink = events
                    if (pendingSharedUris.isNotEmpty()) {
                        events?.success(pendingSharedUris.size)
                    }
                }
                override fun onCancel(arguments: Any?) { shareEventSink = null }
            })
        // 冷启动：Intent 在 onCreate 就到位，但此时 sink 还没注册，
        // 只缓存 URI；Dart 侧 register() 时会主动 getPendingSharedFiles 取走
        handleSharedIntent(intent)

        // MethodChannel: 平台方法调用
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getIntentFlags" -> {
                        val flags = intent?.flags ?: 0
                        result.success(flags)
                    }
                    "isBroughtToFront" -> {
                        val flags = intent?.flags ?: 0
                        // FLAG_ACTIVITY_BROUGHT_TO_FRONT = 0x04000000
                        val broughtToFront = (flags and 0x04000000) != 0
                        result.success(broughtToFront)
                    }
                    "ignoreBatteryOptimization" -> {
                        requestIgnoreBatteryOptimization()
                        result.success(true)
                    }
                    // 其它 App 是否正在播放音频（判断进画中画/播放前是否要先提示）
                    "isOtherAudioPlaying" -> {
                        result.success(isOtherAudioPlaying())
                    }
                    "isScreenOn" -> {
                        result.success(isScreenOn())
                    }
                    "getApkSignatureSha256" -> {
                        result.success(getApkSignatureSha256())
                    }
                    "getScreenOffTimeout" -> {
                        result.success(getScreenOffTimeout())
                    }
                    "getFreeSpace" -> {
                        result.success(getFreeSpace(call.argument<String>("path")))
                    }
                    else -> result.notImplemented()
                }
            }

        // SAF 文件读取：分享/导出的 JSON 再从系统文件管理器导入时，
        // Flutter 的 XFile.path 是 content:// URI，Dart 侧无法用 File 读取。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SAF_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "readFile") {
                    val uriString = call.argument<String>("uri")
                    if (uriString.isNullOrEmpty()) {
                        result.error("SAF_EMPTY_URI", "uri is empty", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = Uri.parse(uriString)
                        val text = contentResolver.openInputStream(uri)?.use { input ->
                            input.bufferedReader(Charsets.UTF_8).use { it.readText() }
                        }
                        if (text == null) {
                            result.error("SAF_READ_FAILED", "cannot open $uriString", null)
                        } else {
                            result.success(text)
                        }
                    } catch (e: Exception) {
                        result.error("SAF_READ_FAILED", e.message ?: e.toString(), null)
                    }
                } else if (call.method == "readBytes") {
                    // 二进制 SAF 读取：分享进来的备份 zip 是 content:// URI，
                    // 必须拿到原始字节落临时文件才能交给 Restore 恢复。
                    val uriString = call.argument<String>("uri")
                    if (uriString.isNullOrEmpty()) {
                        result.error("SAF_EMPTY_URI", "uri is empty", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = Uri.parse(uriString)
                        val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        if (bytes == null) {
                            result.error("SAF_READ_FAILED", "cannot open $uriString", null)
                        } else {
                            result.success(bytes)
                        }
                    } catch (e: Exception) {
                        result.error("SAF_READ_FAILED", e.message ?: e.toString(), null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // 画中画（系统级悬浮窗）通道：只在系统支持时可用
        registerPipChannel(flutterEngine)

        // 剪贴板变化：Android 有真正的事件 API（OnPrimaryClipChangedListener）
        //
        // 这里既暴露事件流（Dart 收到事件才决定是否读内容），也保留计数
        // 供轮询兜底（旧二进制/事件不可用时）。
        registerClipboardWatcher()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CLIPBOARD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "changeCount" -> result.success(clipboardChangeCount)
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CLIPBOARD_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    clipboardEventSink = events
                    registerClipboardWatcher()
                }

                override fun onCancel(arguments: Any?) {
                    clipboardEventSink = null
                }
            })

        // EventChannel: 屏幕开关状态流
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    screenEventSink = events
                    registerScreenReceiver()
                }

                override fun onCancel(arguments: Any?) {
                    screenEventSink = null
                    unregisterScreenReceiver()
                }
            })
    }

    override fun onDestroy() {
        super.onDestroy()
        unregisterScreenReceiver()
    }

    /**
     * 请求加入电池优化白名单
     *
     * 对应原项目 SystemUtils.ignoreBatteryOptimization(activity)
     *
     * 通过 PowerManager.isIgnoringBatteryOptimizations 判断当前 APP 是否已加入
     * 电池优化白名单，若未加入则弹出系统设置对话框
     * （Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS）。
     */
    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimization() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return

        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return
        val hasIgnored = powerManager.isIgnoringBatteryOptimizations(packageName)
        // 判断当前APP是否有加入电池优化的白名单，如果没有，弹出加入电池优化的白名单的设置对话框。
        if (!hasIgnored) {
            try {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                intent.data = Uri.parse("package:$packageName")
                startActivity(intent)
            } catch (_: Throwable) {
            }
        }
    }

    /**
     * 检测屏幕是否亮起
     *
     * 对应原项目 SystemUtils.isScreenOn()
     *
     * 通过 DisplayManager 获取所有 Display，判断是否存在非 STATE_OFF 的屏幕。
     */
    private fun isScreenOn(): Boolean {
        val displayManager =
            getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
                ?: return true
        return displayManager.displays.filterNotNull().any {
            it.state != Display.STATE_OFF
        }
    }

    /**
     * 获取指定路径所在分区的可用空间（字节），对应原项目 File.usableSpace
     *
     * Android 上通过 StatFs 获取。路径尚不存在时（接收端会先建目录）逐级
     * 回退到最近的已存在父目录，否则 StatFs 会直接抛错。
     * 取不到时返回 0，由调用方按「空间不足」处理——与误判为空间充足相比，
     * 这是安全的方向。
     */
    private fun getFreeSpace(path: String?): Long {
        if (path.isNullOrBlank()) return 0L
        return try {
            var probe = java.io.File(path)
            while (!probe.exists() && probe.parent != null) {
                probe = java.io.File(probe.parent)
            }
            val stat = android.os.StatFs(probe.path)
            stat.availableBlocksLong * stat.blockSizeLong
        } catch (_: Throwable) {
            0L
        }
    }

    /**
     * 获取 APK 签名证书的 SHA256（大写十六进制字符串）
     *
     * 对应原项目 AppConst.kt L85-94:
     *   private val sha256Signature: String by lazy {
     *       val packageInfo = appCtx.packageManager.getPackageInfo(
     *           appCtx.packageName, PackageManager.GET_SIGNATURES)
     *       DigestUtil.sha256Hex(packageInfo.signatures!![0].toByteArray()).uppercase()
     *   }
     *
     * 实现：
     * - API 28+ 使用 GET_SIGNING_CERTIFICATES + signingInfo.apkContentsSigners
     * - 低版本回退 GET_SIGNATURES + packageInfo.signatures（已废弃但兼容）
     * - 计算 SHA256 大写十六进制（对齐原项目 DigestUtil.sha256Hex + uppercase）
     */
    private fun getApkSignatureSha256(): String? {
        return try {
            val pm = packageManager
            val signatureBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                // API 28+: 使用新的签名信息 API
                val packageInfo = pm.getPackageInfo(
                    packageName, PackageManager.GET_SIGNING_CERTIFICATES
                )
                packageInfo.signingInfo?.apkContentsSigners?.firstOrNull()?.toByteArray()
            } else {
                // API < 28: 回退到已废弃的 GET_SIGNATURES
                @Suppress("DEPRECATION")
                val packageInfo = pm.getPackageInfo(
                    packageName, PackageManager.GET_SIGNATURES
                )
                @Suppress("DEPRECATION")
                packageInfo.signatures?.firstOrNull()?.toByteArray()
            }
            if (signatureBytes == null) return null
            val digest = MessageDigest.getInstance("SHA-256").digest(signatureBytes)
            digest.joinToString("") { "%02X".format(it) }
        } catch (_: Throwable) {
            null
        }
    }

    /**
     * 获取系统息屏时间（毫秒）
     *
     * 对应原项目 ContextExtensions.sysScreenOffTime:
     *   Settings.System.getInt(contentResolver, Settings.System.SCREEN_OFF_TIMEOUT)
     *
     * 用于 ReadBookActivity.screenOffTimerStart 中 val t = screenTimeOut - sysScreenOffTime 的计算
     */
    private fun getScreenOffTimeout(): Int {
        return try {
            Settings.System.getInt(contentResolver, Settings.System.SCREEN_OFF_TIMEOUT)
        } catch (_: Throwable) {
            0
        }
    }


    /// 注册剪贴板变化监听（只计数，不读内容）
    private fun registerClipboardWatcher() {
        if (clipboardWatcher != null) return
        val manager = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return
        val listener = ClipboardManager.OnPrimaryClipChangedListener {
            clipboardChangeCount++
            clipboardEventSink?.success(true)
        }
        try {
            manager.addPrimaryClipChangedListener(listener)
            clipboardWatcher = listener
        } catch (_: Throwable) {
        }
    }
    private fun registerScreenReceiver() {
        if (screenReceiver != null) return

        screenReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                when (intent?.action) {
                    Intent.ACTION_SCREEN_ON -> screenEventSink?.success("screen_on")
                    Intent.ACTION_SCREEN_OFF -> screenEventSink?.success("screen_off")
                }
            }
        }

        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(screenReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(screenReceiver, filter)
        }
    }

    private fun unregisterScreenReceiver() {
        screenReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
            screenReceiver = null
        }
    }

    // ==================== 画中画（系统级悬浮窗） ====================

    /**
     * 是否支持画中画（对应 Android 8.0+ 且设备声明了该特性）。
     *
     * 上游 legado 的「悬浮窗」是 Service + SYSTEM_ALERT_WINDOW 的自绘窗口，
     * Flutter 端无法把 video 纹理搬进原生浮窗，因此这里用系统 PiP：
     * 效果同样是「浮在其它 App 之上继续播放」，且不需要悬浮窗权限。
     */
    /** 其它应用是否正在播放音频（AudioManager.isMusicActive） */
    private fun isOtherAudioPlaying(): Boolean {
        return try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            audioManager?.isMusicActive == true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isPipSupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }

    /** 是否正处于画中画（低于 API 26 一律 false，避免 NewApi 风险） */
    private fun isInPipMode(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            isInPictureInPictureMode
        } else {
            false
        }
    }

    private fun enterPip(width: Int, height: Int): Boolean {
        if (!isPipSupported()) return false
        return try {
            val ratio = Rational(
                if (width > 0) width else 16,
                if (height > 0) height else 9
            )
            val params = PictureInPictureParams.Builder()
                .setAspectRatio(ratio)
                .build()
            setPictureInPictureParams(params)
            enterPictureInPictureMode(params)
        } catch (_: Throwable) {
            false
        }
    }

    private fun registerPipChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(isPipSupported())
                    "isInPip" -> result.success(isInPipMode())
                    "enter" -> {
                        val width = call.argument<Int>("width") ?: 16
                        val height = call.argument<Int>("height") ?: 9
                        result.success(enterPip(width, height))
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    pipEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    pipEventSink = null
                }
            })
    }

    /** 画中画状态变化：Dart 侧据此隐藏控制层 */
    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipEventSink?.success(isInPictureInPictureMode)
    }
}
