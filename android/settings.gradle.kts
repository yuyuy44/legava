pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // 关于升级到 AGP 9.0+ / Kotlin 2.3.20：
    // Flutter 会告警要求这两个下限，但 AGP 9 默认启用新 DSL（android.newDsl=true），
    // 构建脚本中的 `android {}` / `kotlinOptions { jvmTarget }` 已被移除，
    // 直接升级会以 3 个脚本编译错误失败（Script compilation errors），
    // 属破坏性迁移，需重写构建脚本并连带验证各插件兼容性。
    // 因此暂保持在 8.11.1 / 2.2.20（当前可正常构建），待整体迁移时再处理。
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

include(":app")
