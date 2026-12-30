# Windows PowerShell 5.1. Only run on a trusted APEX build you have reviewed.
[CmdletBinding()]
param(
  [string]$PreviousApk,
  [switch]$CheckPhone,
  [switch]$CreateKey
)
$ErrorActionPreference = 'Stop'
$sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
if ($env:ANDROID_HOME) { $sdk = $env:ANDROID_HOME }
$tools = Join-Path $sdk 'build-tools\36.0.0'
$jbr = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr\bin'
$java = Join-Path $jbr 'java.exe'
$keytool = Join-Path $jbr 'keytool.exe'
$signer = Join-Path $tools 'lib\apksigner.jar'
$aapt = Join-Path $tools 'aapt.exe'
$adb = Join-Path $sdk 'platform-tools\adb.exe'
$homeDir = Join-Path $env:USERPROFILE '.apex-signing'
$key = Join-Path $homeDir 'apex-release.p12'
$pin = Join-Path $homeDir 'apex-cert.sha256'
$apk = Join-Path $PSScriptRoot 'apex-unsigned.apk'
foreach ($file in @($java,$keytool,$signer,$aapt,$apk)) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing file: $file" }
}
function Get-ApexVersion([string]$Path) {
    $info = & $aapt dump badging $Path
    if ($LASTEXITCODE -ne 0 -or !($info[0] -match "^package: name='dev\.akshay\.apex' versionCode='([0-9]+)'")) {
        throw 'Expected the APEX application package.'
    }
    return [long]$Matches[1]
}
function Get-ApexCertificate([string]$Path) {
    $info = & $java -jar $signer verify --print-certs $Path
    $lines = @($info | Where-Object { $_ -match '^Signer #[0-9]+ certificate SHA-256 digest:' })
    if ($LASTEXITCODE -ne 0 -or $lines.Count -ne 1 -or !($lines[0] -match 'digest: ([a-fA-F0-9]{64})$')) {
        throw 'Cannot verify a single Android signing certificate.'
    }
    return $Matches[1].ToLowerInvariant()
}
$version = Get-ApexVersion $apk
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $work | Out-Null
try {
    if ($CheckPhone) {
        $paths = & $adb shell pm path dev.akshay.apex
        $base = @($paths | Where-Object { $_ -match '^package:/.+/base\.apk$' })
        if ($LASTEXITCODE -ne 0 -or $base.Count -ne 1) { throw 'Connect one authorised APEX phone, or use -PreviousApk with its original APK.' }
        $PreviousApk = Join-Path $work 'installed.apk'
        & $adb pull ($base[0].Substring(8)) $PreviousApk
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read installed APK.' }
    }
    if ($PreviousApk) {
        $previousVersion = Get-ApexVersion $PreviousApk
        $previousCert = Get-ApexCertificate $PreviousApk
        Write-Host "Previous APK build $previousVersion certificate SHA-256: $previousCert"
        if ($previousVersion -gt $version) { throw 'The installed version is newer. Do not downgrade.' }
    }
    if (!(Test-Path -LiteralPath $key)) {
        if (Test-Path -LiteralPath $pin) { throw 'Restore your original apex-release.p12 from backup.' }
        if (!$CreateKey) { throw 'No local key. Restore your existing key, or use -CreateKey for the first owner-signed APK only.' }
        Write-Host 'If you previously made a permanent APEX key, recover it instead. Keep the key and password backed up separately.'
        if ((Read-Host 'Type CREATE only for the first permanent key') -cne 'CREATE') { throw 'Cancelled.' }
        New-Item -ItemType Directory -Force -Path $homeDir | Out-Null
        & $keytool -genkeypair -keystore $key -storetype PKCS12 -alias apex -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=APEX'
        if ($LASTEXITCODE -ne 0) { throw 'Key generation failed.' }
    }
    $der = Join-Path $work 'public.der'
    & $keytool -exportcert -keystore $key -storetype PKCS12 -alias apex -file $der
    if ($LASTEXITCODE -ne 0) { throw 'Check keystore and password.' }
    $expected = (Get-FileHash -LiteralPath $der -Algorithm SHA256).Hash.ToLowerInvariant()
    if ((Test-Path -LiteralPath $pin) -and (Get-Content -LiteralPath $pin -Raw).Trim() -ne $expected) {
        throw 'The signing certificate changed. Recover the original key.'
    }
    $signed = Join-Path $work 'signed.apk'
    & $java -jar $signer sign --ks $key --ks-type PKCS12 --ks-key-alias apex --out $signed $apk
    if ($LASTEXITCODE -ne 0) { throw 'APK signing failed.' }
    $actual = Get-ApexCertificate $signed
    if ($actual -ne $expected -or (Get-ApexVersion $signed) -ne $version) { throw 'Signed APK verification failed.' }
    if (!(Test-Path -LiteralPath $pin)) { Set-Content -LiteralPath $pin -Value $actual -Encoding Ascii }
    $output = Join-Path $PSScriptRoot "APEX-$version.apk"
    Copy-Item -LiteralPath $signed -Destination $output -Force
    Write-Host "Verified $output"
    Write-Host "Signing certificate SHA-256: $actual"
    if (!$PreviousApk) { Write-Warning 'Previous certificate unknown. Use -CheckPhone or -PreviousApk to compare.' }
    elseif ($previousCert -ne $actual) { Write-Warning 'Different signatures. Stop here. Keep the installed app and verify sync and encrypted backup before considering migration.' }
    else { Write-Host 'Signing certificate matches. The APK is eligible for an in-place update.' }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
