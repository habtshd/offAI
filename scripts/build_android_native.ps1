param(
    [string]$Abi = "arm64-v8a",
    [string]$AndroidPlatform = "android-28",
    [string]$BuildType = "Release"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$NativeSource = Join-Path $RepoRoot "native"
$LlamaSource = Join-Path $NativeSource "llama.cpp"
$AndroidJniLibs = Join-Path $RepoRoot "android/app/src/main/jniLibs/$Abi"

$Ndk = $env:ANDROID_NDK
if (-not $Ndk) { $Ndk = $env:ANDROID_NDK_HOME }
if (-not $Ndk) {
    throw "Set ANDROID_NDK or ANDROID_NDK_HOME to your installed Android NDK directory."
}

$Toolchain = Join-Path $Ndk "build/cmake/android.toolchain.cmake"
if (-not (Test-Path $Toolchain)) { throw "Android NDK toolchain not found: $Toolchain" }
if (-not (Test-Path (Join-Path $LlamaSource "CMakeLists.txt"))) {
    throw "llama.cpp is missing. Run: git clone https://github.com/ggml-org/llama.cpp native/llama.cpp"
}
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { throw "CMake is not installed or not on PATH." }
if (-not (Test-Path (Join-Path $RepoRoot "android/app"))) {
    throw "Flutter Android project is missing. From the repo root run: flutter create --platforms=android ."
}
if ($Abi -ne "arm64-v8a") {
    throw "Only arm64-v8a is currently supported and documented by OffAI."
}

$BuildDir = Join-Path $RepoRoot "build/native-android/$Abi"
cmake -S $NativeSource -B $BuildDir -DCMAKE_BUILD_TYPE=$BuildType -DCMAKE_TOOLCHAIN_FILE=$Toolchain -DANDROID_ABI=$Abi -DANDROID_PLATFORM=$AndroidPlatform
if ($LASTEXITCODE -ne 0) { throw "CMake configuration failed with exit code $LASTEXITCODE." }

cmake --build $BuildDir --config $BuildType --parallel
if ($LASTEXITCODE -ne 0) { throw "Native build failed with exit code $LASTEXITCODE." }

$Library = Get-ChildItem -Path $BuildDir -Filter "liboffai_native.so" -File -Recurse | Select-Object -First 1
if (-not $Library) { throw "Build completed but liboffai_native.so was not found under $BuildDir." }

New-Item -ItemType Directory -Force -Path $AndroidJniLibs | Out-Null
$Destination = Join-Path $AndroidJniLibs "liboffai_native.so"
Copy-Item -Path $Library.FullName -Destination $Destination -Force

Write-Host "Packaged native library: $Destination"
Write-Host "This step does not verify runtime loading or token generation."
