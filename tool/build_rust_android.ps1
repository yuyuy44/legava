# 构建 Rust 库的 Android 版本（arm64-v8a / armeabi-v7a / x86_64）
#
# 用法：在项目根目录执行
#   powershell -ExecutionPolicy Bypass -File tool/build_rust_android.ps1
#   powershell -ExecutionPolicy Bypass -File tool/build_rust_android.ps1 -Abis arm64-v8a
#
# 产物：android/app/src/main/jniLibs/<abi>/liblegava_http.so
#       （jniLibs 已 gitignore，和 windows/legava_http.dll 一样不入库）
#
# 为什么用 cdylib 而不是静态库：Android 上把 .so 放进 jniLibs 后，
# Dart 侧 DynamicLibrary.open('liblegava_http.so') 就能加载，不需要改
# CMakeLists、不需要 externalNativeBuild，Gradle 也不用配 NDK。
#
# 前置条件：
#   rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
#   （x86 模拟器再加 i686-linux-android）

param(
    # 默认打真机常用的两个 + x86_64（模拟器）。armeabi-v7a 体积换兼容性，
    # 只在明确需要 32 位设备时加。
    [string[]]$Abis = @('arm64-v8a', 'armeabi-v7a', 'x86_64')
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

# ABI -> (rust target, NDK clang 名)。clang 名不含 .cmd 后缀，由宿主决定。
$map = @{
    'arm64-v8a'   = @{ Target = 'aarch64-linux-android';   Clang = 'aarch64-linux-android21-clang' }
    'armeabi-v7a' = @{ Target = 'armv7-linux-androideabi'; Clang = 'armv7a-linux-androideabi21-clang' }
    'x86_64'      = @{ Target = 'x86_64-linux-android';    Clang = 'x86_64-linux-android21-clang' }
    'x86'         = @{ Target = 'i686-linux-android';      Clang = 'i686-linux-android21-clang' }
}

# ---- 定位 NDK ----
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (-not $sdk) { $sdk = 'D:\android\Sdk' }
if (-not (Test-Path $sdk)) {
    Pop-Location
    throw "未找到 Android SDK：请设置 ANDROID_HOME"
}

$ndk = $env:ANDROID_NDK_HOME
if (-not $ndk -or -not (Test-Path $ndk)) {
    # 取版本号最大的那个（字符串排序对 27.x / 28.x 够用）
    $candidates = Get-ChildItem (Join-Path $sdk 'ndk') -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending
    if (-not $candidates) {
        Pop-Location
        throw "未找到 NDK：$sdk\ndk 下没有版本目录"
    }
    $ndk = $candidates[0].FullName
}

# NDK 的 prebuilt 目录按**宿主**区分。同一份脚本要在 CI 的 ubuntu runner 上跑，
# 所以不能写死 windows-x86_64（PowerShell 7 在 Linux/macOS 上也能执行本脚本）。
$hostTriple = if ($IsWindows -or $env:OS -eq 'Windows_NT') {
    'windows-x86_64'
} elseif ($IsMacOS) {
    'darwin-x86_64'
} else {
    'linux-x86_64'
}
$bin = Join-Path $ndk "toolchains/llvm/prebuilt/$hostTriple/bin"
if (-not (Test-Path $bin)) {
    Pop-Location
    throw "NDK 工具链路径不存在: $bin"
}
Write-Host "==> NDK: $ndk ($hostTriple)"

# Windows 下 clang 是 .cmd 包装脚本，其它平台是可执行文件
$clangSuffix = if ($hostTriple -like 'windows*') { '.cmd' } else { '' }
$llvmAr = if ($hostTriple -like 'windows*') { 'llvm-ar.exe' } else { 'llvm-ar' }

$outRoot = Join-Path $root 'android/app/src/main/jniLibs'

foreach ($abi in $Abis) {
    $info = $map[$abi]
    if (-not $info) {
        Pop-Location
        throw "未知 ABI: $abi（可选 $($map.Keys -join ', ')）"
    }
    $target = $info.Target
    $clang = Join-Path $bin ($info.Clang + $clangSuffix)
    if (-not (Test-Path $clang)) {
        Pop-Location
        throw "找不到 $abi 的编译器: $clang"
    }

    # cargo 交叉编译需要三件事：linker、cc（ring 的 C/汇编部分）、ar
    $envName = 'CARGO_TARGET_' + ($target.ToUpper() -replace '-', '_') + '_LINKER'
    Set-Item -Path "env:$envName" -Value $clang
    Set-Item -Path "env:CC_$($target -replace '-', '_')" -Value $clang
    Set-Item -Path "env:AR_$($target -replace '-', '_')" -Value (Join-Path $bin $llvmAr)

    Write-Host "==> 构建 $abi ($target)"
    cargo build --release --manifest-path rust/legava_http/Cargo.toml --target $target
    if ($LASTEXITCODE -ne 0) {
        Pop-Location
        throw "$abi 构建失败"
    }

    $so = Join-Path $root "rust/legava_http/target/$target/release/liblegava_http.so"
    if (-not (Test-Path $so)) {
        Pop-Location
        throw "未找到产物: $so"
    }

    $dest = Join-Path $outRoot $abi
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Copy-Item $so (Join-Path $dest 'liblegava_http.so') -Force
    Write-Host "==> $abi -> $dest/liblegava_http.so ($((Get-Item $so).Length) bytes)"
}

Pop-Location
Write-Host '==> 完成'
