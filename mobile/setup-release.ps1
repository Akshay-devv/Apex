# Run on the repository owner's Windows computer. Nothing secret is committed.
$ErrorActionPreference = "Stop"
$repo = "Akshay-devv/Apex"
$folder = Join-Path $env:USERPROFILE ".apex-signing"
$keystore = Join-Path $folder "apex-release.p12"
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "Install GitHub CLI (winget install --id GitHub.cli -e), open a new PowerShell, run gh auth login, then rerun this script."
}
& gh auth status
if ($LASTEXITCODE -ne 0) { throw "Run gh auth login first using your GitHub account." }
$keytool = Join-Path $env:ProgramFiles "Android\Android Studio\jbr\bin\keytool.exe"
if (-not (Test-Path $keytool)) {
    $command = Get-Command keytool.exe -ErrorAction SilentlyContinue
    if (-not $command) { throw "Install Android Studio's bundled JDK or a current JDK first." }
    $keytool = $command.Source
}
$existingSecrets = & gh secret list --repo $repo --json name --jq '.[].name'
if ($LASTEXITCODE -ne 0) { throw "Could not read repository secret names. Check repository access." }
if (-not (Test-Path $keystore) -and ($existingSecrets -contains "APEX_KEYSTORE_B64" -or $existingSecrets -contains "APEX_SIGNING_PASSWORD")) {
    throw "Signing secrets already exist. Recover and reuse the original keystore; do not generate a replacement."
}
if (-not (Test-Path $keystore)) {
    Write-Host "A new permanent signing key will be saved outside the repo at: $keystore"
    Write-Host "Keep this file and its password in secure independent backups. Losing them prevents in-place app updates."
    if ((Read-Host "Type CREATE to create the first permanent APEX key") -cne "CREATE") { throw "Cancelled." }
}
else {
    Write-Host "Reusing the existing local key: $keystore"
    Write-Host "Ensure it is the same key previously used to sign APEX releases."
    if ((Read-Host "Type REUSE to continue with this exact key") -cne "REUSE") { throw "Cancelled." }
}
$secure = Read-Host "Enter a strong signing password (16+ printable ASCII characters, no spaces)" -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ($password -notmatch '^[!-~]{16,128}$') { throw "Password must be 16–128 printable ASCII characters without spaces." }
    $env:APEX_SIGNING_PASSWORD = $password
    if (-not (Test-Path $keystore)) {
        $confirm = Read-Host "Confirm signing password" -AsSecureString
        $checkPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($confirm)
        try {
            if ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($checkPtr) -cne $password) { throw "Passwords do not match." }
        } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($checkPtr) }
        New-Item -ItemType Directory -Force $folder | Out-Null
        & $keytool -genkeypair -keystore $keystore -storetype PKCS12 -alias apex -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=APEX" -storepass:env APEX_SIGNING_PASSWORD -keypass:env APEX_SIGNING_PASSWORD
        if ($LASTEXITCODE -ne 0) { throw "Key generation failed." }
    }
    & $keytool -list -keystore $keystore -storetype PKCS12 -alias apex -storepass:env APEX_SIGNING_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw "Cannot open the keystore. Check your signing password." }
    [Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)) | & gh secret set APEX_KEYSTORE_B64 --repo $repo
    if ($LASTEXITCODE -ne 0) { throw "Could not save keystore secret." }
    $password | & gh secret set APEX_SIGNING_PASSWORD --repo $repo
    if ($LASTEXITCODE -ne 0) { throw "Could not save password secret." }
    Write-Host "Signing secrets configured. Keep the keystore and password safe; never upload them to the repository or send them in chat."
    Write-Host "Run the APEX Signed Release workflow from GitHub Actions (main branch)."
} finally {
    Remove-Item Env:APEX_SIGNING_PASSWORD -ErrorAction SilentlyContinue
    $password = $null
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
}
