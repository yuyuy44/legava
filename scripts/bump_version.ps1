<#
.SYNOPSIS
统一更新项目版本号。

.DESCRIPTION
修改 pubspec.yaml 的 version 字段，并可创建同名 git 标签（可选推送）。

pubspec.yaml 是本项目版本号的唯一数据源：Android 的 versionName/versionCode
（flutter.versionName / flutter.versionCode）与 iOS 的
$(FLUTTER_BUILD_NAME) / $(FLUTTER_BUILD_NUMBER) 都在构建时从它读取，
因此只需维护这一处。

.EXAMPLE
.\tool\bump_version.ps1 1.0.1
  将版本设为 1.0.1，build number 自动自增（1.0.1+2）

.EXAMPLE
.\tool\bump_version.ps1 1.0.1+5
  显式指定 build number

.EXAMPLE
.\tool\bump_version.ps1 1.0.1 -Tag -Push
  改版本、创建 v1.0.1 标签并推送（推送标签会触发构建与发布 Release）
#>
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Version,

    [switch]$Tag,
    [switch]$Push
)

$ErrorActionPreference = 'Stop'

$pubspec = Join-Path $PSScriptRoot '..\pubspec.yaml' | Resolve-Path | ForEach-Object { $_.Path }

# 解析目标版本：x.y.z 或 x.y.z+build
if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$') {
    Write-Error "版本号格式无效: '$Version'。应为 x.y.z 或 x.y.z+build（如 1.0.1 或 1.0.1+5）"
}

$newName = "$($Matches[1]).$($Matches[2]).$($Matches[3])"
$newCode = $Matches[4]

# 读取当前版本（用于 build number 自增）
$currentLine = Select-String -Path $pubspec -Pattern '^version:\s*(.+)$'
if (-not $currentLine) {
    Write-Error "pubspec.yaml 中未找到 version 字段"
}
$currentVersion = $currentLine.Matches[0].Groups[1].Value.Trim()

if (-not $newCode) {
    if ($currentVersion -match '\+(\d+)$') {
        $newCode = [string]([int]$Matches[1] + 1)
    }
    else {
        $newCode = '1'
    }
}

$newVersion = "$newName+$newCode"

if ($currentVersion -eq $newVersion) {
    Write-Host "版本未变化: $newVersion" -ForegroundColor Yellow
}
else {
    # 只替换 version 行，保留文件其余内容与格式
    $content = Get-Content $pubspec -Encoding UTF8
    $updated = $content | ForEach-Object {
        if ($_ -match '^version:\s*') { "version: $newVersion" } else { $_ }
    }
    [System.IO.File]::WriteAllLines($pubspec, $updated, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "pubspec.yaml: $currentVersion -> $newVersion" -ForegroundColor Green
}

if ($Tag) {
    $tagName = "v$newName"
    $existing = git tag --list $tagName 2>$null
    if ($existing) {
        Write-Warning "标签 $tagName 已存在，跳过创建"
    }
    else {
        git tag -a $tagName -m "v$newName"
        Write-Host "已创建标签 $tagName" -ForegroundColor Green

        if ($Push) {
            git push origin $tagName
            Write-Host "已推送 $tagName（将触发构建与发布）" -ForegroundColor Green
        }
        else {
            Write-Host "提示: 推送标签以发布 -> git push origin $tagName" -ForegroundColor Cyan
        }
    }
}
else {
    Write-Host "提示: 未指定 -Tag。提交后可运行 -> git tag -a v$newName -m 'v$newName' && git push origin v$newName" -ForegroundColor Cyan
}
