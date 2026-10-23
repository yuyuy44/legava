plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "xy.legava.reader"
    // 显式指定为 37：permission_handler_android 需要编译到 SDK 37，
    // 而 flutter.compileSdkVersion 当前是 36，会导致该插件编译失败。
    // （SDK 向后兼容，编译到更高版本不会影响运行范围。）
    compileSdk = 37
    // 沿用 Flutter 官方推荐的 NDK 版本。若本机未安装该版本，AGP 会通过
    // sdkmanager 自动下载（需已接受 SDK 许可）；离线环境可改为
    // `ndkVersion = "<本机已安装版本>"`。
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications 用到 Java 8 的 java.time 等 API，
        // 在 minSdk 24 上需启用 core library desugaring。未启用时 Gradle 直接报：
        //   Dependency ':flutter_local_notifications' requires core library
        //   desugaring to be enabled for :app
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "xy.legava.reader"
        // 显式声明而非沿用 flutter.minSdkVersion：
        // 后者会随本地 Flutter SDK 升级而漂移，导致同一份代码在不同机器上
        // 打出兼容范围不同的包。24 与 Flutter 3.x 官方默认值一致（Android 7.0+）。
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // 关于 ABI 分包：
    // 不要在 gradle 里配置 splits.abi —— Flutter 会默认注入 ndk.abiFilters，
    // 两者同时存在会直接报错
    // ("Conflicting configuration ... in ndk abiFilters cannot be present
    //  when splits abi filters are set")。
    // 需要分包请使用官方参数：flutter build apk --split-per-abi
    // 本项目通过 media_kit / pdfrx(PDFium) / sqlite3 / flutter_js 引入大量 .so，
    // 原生库是体积主要来源，发布时建议加该参数。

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

dependencies {
    // 配合上面的 isCoreLibraryDesugaringEnabled
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
