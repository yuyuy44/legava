# 构建 Rust 同步 HTTP 库（Windows）
#
# 用法：在项目根目录执行
#   powershell -ExecutionPolicy Bypass -File tool/build_rust.ps1
#
# 产物：
#   rust/legava_http/target/release/legava_http.dll
#   复制到 windows/（供 CMake 打包）与 build 输出目录（供调试运行）

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

Write-Host '==> 构建 Rust crate (release)'
cargo build --release --manifest-path rust/legava_http/Cargo.toml

$dll = Join-Path $root 'rust/legava_http/target/release/legava_http.dll'
if (-not (Test-Path $dll)) {
    Pop-Location
    throw "未找到产物: $dll"
}
Write-Host "==> 产物: $dll ($((Get-Item $dll).Length) bytes)"

# 1) 复制到 windows/，交给 CMake 打包进 Bundle
$winDir = Join-Path $root 'windows'
Copy-Item $dll (Join-Path $winDir 'legava_http.dll') -Force
Write-Host "==> 已复制到 windows/legava_http.dll"

# 2) 复制到已存在的构建输出目录，方便直接 flutter run
$outputs = @(
    (Join-Path $root 'build/windows/x64/runner/Release'),
    (Join-Path $root 'build/windows/x64/runner/Debug')
)
foreach ($dir in $outputs) {
    if (Test-Path $dir) {
        Copy-Item $dll (Join-Path $dir 'legava_http.dll') -Force
        Write-Host "==> 已复制到 $dir"
    }
}

Pop-Location
Write-Host '==> 完成'
