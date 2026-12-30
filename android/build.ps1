#requires -Version 5.1
# Builds the Remake Android WebView shell APK without Gradle.
# Usage:  powershell -ExecutionPolicy Bypass -File build.ps1
param(
    [string]$WebDist = "",
    [string]$VersionName = "3.0.2",
    [int]$VersionCode = 30002,
    [string]$JdkHome = "",
    [string]$AndroidSdk = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

function Fail($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }
function Run($file, $arguments) {
    Write-Host "> $file $($arguments -join ' ')"
    & $file @arguments
    if ($LASTEXITCODE -ne 0) { Fail "$file exited with code $LASTEXITCODE" }
}

# Default: the Vite output of this repository's web app.
if (-not $WebDist) { $WebDist = Join-Path $root "..\apps\web\dist" }
if (-not (Test-Path (Join-Path $WebDist "index.html"))) {
    Fail "Web build not found at $WebDist. Run 'pnpm build:data' and 'pnpm build:web' in the repo root first."
}
$WebDist = (Resolve-Path $WebDist).Path

if (-not $JdkHome) {
    if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\javac.exe"))) { $JdkHome = $env:JAVA_HOME }
    elseif (Test-Path "D:\Download\jdk17\extracted\jdk-17.0.20+8\bin\javac.exe") { $JdkHome = "D:\Download\jdk17\extracted\jdk-17.0.20+8" }
    else { Fail "JDK 17 not found. Set JAVA_HOME or pass -JdkHome." }
}
if (-not $AndroidSdk) {
    if ($env:ANDROID_HOME -and (Test-Path (Join-Path $env:ANDROID_HOME "platforms\android-36\android.jar"))) { $AndroidSdk = $env:ANDROID_HOME }
    elseif ($env:ANDROID_SDK_ROOT -and (Test-Path (Join-Path $env:ANDROID_SDK_ROOT "platforms\android-36\android.jar"))) { $AndroidSdk = $env:ANDROID_SDK_ROOT }
    elseif (Test-Path "D:\Download\lx-build\android-sdk\platforms\android-36\android.jar") { $AndroidSdk = "D:\Download\lx-build\android-sdk" }
    else { Fail "Android SDK with platform android-36 not found. Set ANDROID_HOME or pass -AndroidSdk." }
}

$java = Join-Path $JdkHome "bin\java.exe"
$javac = Join-Path $JdkHome "bin\javac.exe"
$keytool = Join-Path $JdkHome "bin\keytool.exe"
$jar = Join-Path $JdkHome "bin\jar.exe"
$androidJar = Join-Path $AndroidSdk "platforms\android-36\android.jar"
$bt = Join-Path $AndroidSdk "build-tools\35.0.0"
$aapt2 = Join-Path $bt "aapt2.exe"
$aapt = Join-Path $bt "aapt.exe"
$d8 = Join-Path $bt "d8.bat"
$zipalign = Join-Path $bt "zipalign.exe"
$apksigner = Join-Path $bt "apksigner.bat"
foreach ($p in @($java, $javac, $keytool, $jar, $androidJar, $aapt2, $aapt, $d8, $zipalign, $apksigner)) {
    if (-not (Test-Path $p)) { Fail "Missing tool: $p" }
}
$env:JAVA_HOME = $JdkHome
$env:PATH = (Join-Path $JdkHome "bin") + ";" + (Join-Path $AndroidSdk "platform-tools") + ";" + $env:PATH

# --- signing key (kept out of git; see android/.gitignore) --------------------
$propsFile = Join-Path $root "keystore\keystore.properties"
if (-not (Test-Path $propsFile)) {
    $password = "RemakeApk_" + [guid]::NewGuid().ToString("N").Substring(0, 16)
    New-Item -ItemType Directory -Force -Path (Join-Path $root "keystore") | Out-Null
    @(
        "keystore.password=$password",
        "key.alias=remake",
        "keystore.file=keystore/remake-release.jks"
    ) | Set-Content -Encoding ASCII -Path $propsFile
    Write-Host "No keystore.properties found; generated a new signing key." -ForegroundColor Yellow
    Write-Host "For upgradeable builds keep android/keystore/ private and reuse the same key." -ForegroundColor Yellow
}
$props = @{}
Get-Content $propsFile | ForEach-Object {
    if ($_ -match "^\s*([^#=]+?)\s*=\s*(.*?)\s*$") { $props[$Matches[1]] = $Matches[2] }
}
$ksPassword = $props["keystore.password"]
$keyAlias = $props["key.alias"]
$ksFile = Join-Path $root $props["keystore.file"]
if (-not (Test-Path $ksFile)) {
    Write-Host "Generating release keystore at $ksFile"
    Run $keytool @("-genkeypair", "-keystore", $ksFile, "-storetype", "PKCS12",
        "-alias", $keyAlias, "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000",
        "-storepass", $ksPassword, "-keypass", $ksPassword,
        "-dname", "CN=wfxs666, OU=Remake, O=wfxs666, C=CN")
}

# --- assemble -----------------------------------------------------------------
$build = Join-Path $root "build"
if (Test-Path $build) { Remove-Item -Recurse -Force $build }
New-Item -ItemType Directory -Force -Path $build, (Join-Path $build "classes"), (Join-Path $build "dex"), (Join-Path $build "assets\www"), (Join-Path $root "release") | Out-Null

Copy-Item -Recurse -Force (Join-Path $WebDist "*") (Join-Path $build "assets\www")

Run $aapt2 @("compile", "--dir", (Join-Path $root "res"), "-o", (Join-Path $build "res.zip"))
Run $aapt2 @("link", "-o", (Join-Path $build "base-unaligned.apk"),
    "-I", $androidJar,
    "--manifest", (Join-Path $root "AndroidManifest.xml"),
    "-R", (Join-Path $build "res.zip"),
    "--auto-add-overlay",
    "--version-code", "$VersionCode", "--version-name", $VersionName)

Run $javac @("--release", "8", "-encoding", "UTF-8", "-nowarn",
    "-classpath", $androidJar, "-d", (Join-Path $build "classes"),
    (Join-Path $root "src\com\wfxs666\remake\MainActivity.java"))

Run $jar @("cf", (Join-Path $build "classes.jar"), "-C", (Join-Path $build "classes"), ".")
Run $d8 @("--release", "--min-api", "26", "--lib", $androidJar,
    "--output", (Join-Path $build "dex"), (Join-Path $build "classes.jar"))
if (-not (Test-Path (Join-Path $build "dex\classes.dex"))) { Fail "d8 did not produce classes.dex" }

# Add web assets and classes.dex with proper forward-slash zip paths.
Run "python" @((Join-Path $root "tools\package_apk.py"),
    (Join-Path $build "base-unaligned.apk"),
    (Join-Path $build "assets\www"),
    (Join-Path $build "dex\classes.dex"))

Run $zipalign @("-f", "-p", "4", (Join-Path $build "base-unaligned.apk"), (Join-Path $build "base-aligned.apk"))

$outApk = Join-Path $root ("release\remake-v" + $VersionName + ".apk")
$env:REMAKE_KS_PASS = $ksPassword
Run $apksigner @("sign", "--ks", $ksFile, "--ks-type", "PKCS12", "--ks-key-alias", $keyAlias,
    "--ks-pass", "env:REMAKE_KS_PASS", "--key-pass", "env:REMAKE_KS_PASS",
    "--min-sdk-version", "26", "--v4-signing-enabled", "false",
    "--out", $outApk, (Join-Path $build "base-aligned.apk"))
Remove-Item Env:\REMAKE_KS_PASS -ErrorAction SilentlyContinue

Run $apksigner @("verify", "--verbose", "--print-certs", $outApk)
Run $aapt @("dump", "badging", $outApk)
Write-Host "APK built: $outApk" -ForegroundColor Green
