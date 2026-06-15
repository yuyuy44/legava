package com.example.legado_flutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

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
