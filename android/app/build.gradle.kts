plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.legava.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "io.legava.app"
        // 显式声明而非沿用 flutter.minSdkVersion：
        // 后者会随本地 Flutter SDK 升级而漂移，导致同一份代码在不同机器上
        // 打出兼容范围不同的包。24 与 Flutter 3.x 官方默认值一致（Android 7.0+）。
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // 按 ABI 分包。
    // 本项目通过 media_kit / pdfrx(PDFium) / sqlite3 / flutter_js 引入了大量 .so，
    // 原生库是 APK 体积的主要来源；不打分包时每个用户都要下载全部架构的库。
    splits {
        abi {
            isEnable = true
            reset()
            include("armeabi-v7a", "arm64-v8a", "x86_64")
            // 不额外产出包含全部架构的通用包（体积回到未分包水平）。
            // 如需上架应用商店，可使用 flutter build appbundle 交给商店分发。
            isUniversalApk = false
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")

            // 移除未被引用的资源（drawable/layout/values 等）
            isShrinkResources = true

            // Java/Kotlin 代码混淆保持关闭。
            // 本项目依赖 media_kit / pdfrx / flutter_js 等含 JNI 与反射调用的原生插件，
            // 贸然开启会在运行时才暴露 ClassNotFoundException / NoSuchMethodError。
            // 如需启用：补全 proguard-rules.pro 的 keep 规则并完整回归后，
            // 取消下面两行注释。
            // isMinifyEnabled = true
            // proguardFiles(
            //     getDefaultProguardFile("proguard-android-optimize.txt"),
            //     "proguard-rules.pro",
            // )
        }
    }
}

flutter {
    source = "../.."
}
