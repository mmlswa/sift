param(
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
$env:PUB_CACHE = 'D:\dev\pub-cache-real'
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
$env:Path = 'D:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin;D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin;D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains;' + $env:Path

Push-Location $root
try {
  $buildArgs = @('build', 'hap', '--debug', '--target-platform', 'ohos-x64')
  if (-not $NoLocalDemo) {
    $buildArgs += '--dart-define=SIFT_LOCAL=true'
  }

  $hap = Join-Path $root 'ohos\entry\build\default\outputs\default\entry-default-unsigned.hap'
  if (Test-Path -LiteralPath $hap) {
    Remove-Item -LiteralPath $hap -Force
  }

  & $flutter @buildArgs
  $buildExit = $LASTEXITCODE

  if (-not (Test-Path -LiteralPath $hap)) {
    throw "flutter build hap failed with exit code $buildExit and no HAP was produced"
  }
  if ($buildExit -ne 0) {
    Write-Warning "flutter exited $buildExit (usually the unsigned debug signing prompt); unsigned HAP is present."
  }
  Write-Host "HAP: $hap"

  if ($Install) {
    & $hdc tconn 127.0.0.1:5555 | Out-Host
    & $hdc install -r $hap | Out-Host
    if ($LASTEXITCODE -ne 0) {
      throw "hdc install failed with exit code $LASTEXITCODE"
    }
    & $hdc shell aa start -a EntryAbility -b com.sift.sift | Out-Host
  }
}
finally {
  Pop-Location
}
