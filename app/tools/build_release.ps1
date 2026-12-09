param(
    [string]$ApiKey = $env:SIFT_API_KEY,
    [string]$BaseUrl = "https://api.deepseek.com",
    [string]$Model = "deepseek-flash"
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ApiKey)) {
    throw "缺少 SIFT_API_KEY：先设置环境变量，或传 -ApiKey。Key 不写进仓库。"
}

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
    & $flutter build apk --release `
        "--dart-define=SIFT_API_KEY=$ApiKey" `
        "--dart-define=SIFT_BASE_URL=$BaseUrl" `
        "--dart-define=SIFT_MODEL=$Model"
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
