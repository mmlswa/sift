param(
  [switch]$Release,
  [switch]$Arm64,
  [switch]$Install,
  [switch]$NoLocalDemo
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$flutter = 'D:\dev\tools\flutter-ohos\bin\flutter.bat'
$hdc = 'D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
$expected = '3.44.9+ohos-1.0.0'

if (-not (Test-Path -LiteralPath $flutter)) {
  throw "Flutter-OH not found: $flutter"
}

$versionLine = (& $flutter --version 2>$null | Select-Object -First 1)
if ($versionLine -notmatch '3\.44\.9\+ohos-1\.0\.0') {
  throw "Expected Flutter $expected, got: $versionLine"
}

$env:DEVECO_SDK_HOME = 'D:\Program Files\Huawei\DevEco Studio\sdk'
$env:HOS_SDK_HOME = 'D:\Program Files\Huawei\DevEco Studio\sdk'
$env:PUB_CACHE = 'D:\dev\pub-cache-real'
$env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:Path = 'D:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin;D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin;D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains;' + $env:Path

$mode = if ($Release) { 'release' } else { 'debug' }
$target = if ($Arm64) { 'ohos-arm64' } else { 'ohos-x64' }
$arch = if ($Arm64) { 'arm64' } else { 'x64' }

Push-Location $root
try {
  $buildArgs = @('build', 'hap', "--$mode", '--target-platform', $target)
  if (-not $Release -and -not $NoLocalDemo) {
    $buildArgs += '--dart-define=SIFT_LOCAL=true'
  }

  $outDir = Join-Path $root 'ohos\entry\build\default\outputs\default'
  if (Test-Path -LiteralPath $outDir) {
    Get-ChildItem -LiteralPath $outDir -Filter '*.hap' -File | Remove-Item -Force
  }

  & $flutter @buildArgs
  $buildExit = $LASTEXITCODE

  $hap = Get-ChildItem -LiteralPath $outDir -Filter '*.hap' -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (-not $hap) {
    throw "flutter build hap failed with exit code $buildExit and no HAP was produced"
  }
  if ($buildExit -ne 0) {
    Write-Warning "flutter exited $buildExit (usually the unsigned signing prompt); HAP is present."
  }

  $version = (Select-String -Path (Join-Path $root 'pubspec.yaml') `
    -Pattern '^version:\s*([0-9.]+)\+' | Select-Object -First 1).Matches.Groups[1].Value
  $distDir = Join-Path (Split-Path -Parent $root) 'dist'
  New-Item -ItemType Directory -Force -Path $distDir | Out-Null
  $copy = Join-Path $distDir "Sift-$version-ohos-$arch-$mode.hap"
  Copy-Item -LiteralPath $hap.FullName -Destination $copy -Force

  Write-Host "HAP: $($hap.FullName)"
  Write-Host "COPY: $copy"
  Write-Host "BYTES: $((Get-Item -LiteralPath $copy).Length)"
  Write-Host "SHA256: $((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash)"

  if ($Install) {
    & $hdc tconn 127.0.0.1:5555 | Out-Host
    & $hdc install -r $copy | Out-Host
    if ($LASTEXITCODE -ne 0) {
      throw "hdc install failed with exit code $LASTEXITCODE"
    }
    & $hdc shell aa start -a EntryAbility -b com.sift.sift | Out-Host
  }
}
finally {
  Pop-Location
}
