package com.example.legado_flutter

import android.annotation.SuppressLint
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.Display
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.legado.flutter/platform"
    private val SCREEN_EVENT_CHANNEL = "com.legado.flutter/screen_status"

    private var screenReceiver: BroadcastReceiver? = null
    private var screenEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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
                    "isScreenOn" -> {
                        result.success(isScreenOn())
                    }
                    "getApkSignatureSha256" -> {
                        result.success(getApkSignatureSha256())
                    }
                    "getScreenOffTimeout" -> {
                        result.success(getScreenOffTimeout())
                    }
                    else -> result.notImplemented()
                }
            }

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
}
