param(
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"

# 公开包使用 BYOK：构建脚本不再接收或注入任何模型 Key。
# release 签名从仓库外的 ..\keys\key.properties 读取，见 android/app/build.gradle.kts。
$appDir = Split-Path -Parent $PSScriptRoot
$flutter = if ($env:FLUTTER_ROOT) {
    Join-Path $env:FLUTTER_ROOT "bin\flutter.bat"
} else {
    "flutter"
}
$distDir = Join-Path (Split-Path -Parent $appDir) "dist"
$apk = Join-Path $appDir "build\app\outputs\flutter-apk\app-release.apk"

Push-Location $appDir
try {
    if (-not $SkipTests) {
        & $flutter analyze
        if ($LASTEXITCODE -ne 0) { throw "flutter analyze 失败，退出码 $LASTEXITCODE" }
        & $flutter test
        if ($LASTEXITCODE -ne 0) { throw "flutter test 失败，退出码 $LASTEXITCODE" }
    }

    & $flutter build apk --release
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build 失败，退出码 $LASTEXITCODE"
    }

    New-Item -ItemType Directory -Force -Path $distDir | Out-Null
    $version = (Select-String -Path (Join-Path $appDir "pubspec.yaml") `
        -Pattern '^version:\s*([0-9.]+)\+' | Select-Object -First 1).Matches.Groups[1].Value
    $target = Join-Path $distDir "Sift-$version.apk"
    Copy-Item -LiteralPath $apk -Destination $target -Force
    $hash = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
    $size = (Get-Item -LiteralPath $target).Length
    Write-Output "APK: $target"
    Write-Output "Bytes: $size"
    Write-Output "SHA256: $hash"
} finally {
    Pop-Location
}
