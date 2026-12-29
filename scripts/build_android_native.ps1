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
$LlamaCommit = (Get-Content (Join-Path $NativeSource "LLAMA_CPP_VERSION") -Raw).Trim()

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Git is required to fetch the pinned llama.cpp source."
}
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
    throw "CMake is not installed or not on PATH."
}

$Ndk = $env:ANDROID_NDK
if (-not $Ndk) { $Ndk = $env:ANDROID_NDK_HOME }
if (-not $Ndk) {
    throw "Set ANDROID_NDK or ANDROID_NDK_HOME to your installed Android NDK directory."
}
$Toolchain = Join-Path $Ndk "build/cmake/android.toolchain.cmake"
if (-not (Test-Path $Toolchain)) { throw "Android NDK toolchain not found: $Toolchain" }
if (-not (Test-Path (Join-Path $RepoRoot "android/app"))) {
    throw "Flutter Android project is missing. From the repo root run: flutter create --platforms=android ."
}
if ($Abi -ne "arm64-v8a") {
    throw "Only arm64-v8a is currently supported and documented by OffAI."
}

# Always build against the reviewed, pinned llama.cpp revision.
if (-not (Test-Path (Join-Path $LlamaSource ".git"))) {
    if (Test-Path $LlamaSource) {
        throw "native/llama.cpp exists but is not a Git checkout. Move it aside before building."
    }
    git clone https://github.com/ggml-org/llama.cpp $LlamaSource
    if ($LASTEXITCODE -ne 0) { throw "Could not clone llama.cpp." }
}

$Remote = git -C $LlamaSource remote get-url origin
if ($LASTEXITCODE -ne 0 -or $Remote -notmatch "ggml-org/llama.cpp") {
    throw "native/llama.cpp origin must point to https://github.com/ggml-org/llama.cpp."
}
$Changes = git -C $LlamaSource status --porcelain
if ($LASTEXITCODE -ne 0) { throw "Could not inspect the llama.cpp checkout." }
if ($Changes) {
    throw "native/llama.cpp has local changes. Commit or stash them before switching to the pinned revision."
}

git -C $LlamaSource fetch --depth 1 origin $LlamaCommit
if ($LASTEXITCODE -ne 0) { throw "Could not fetch pinned llama.cpp revision $LlamaCommit." }
git -C $LlamaSource checkout --detach $LlamaCommit
if ($LASTEXITCODE -ne 0) { throw "Could not check out pinned llama.cpp revision $LlamaCommit." }

$ActualCommit = (git -C $LlamaSource rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $ActualCommit -ne $LlamaCommit) {
    throw "llama.cpp revision mismatch. Expected $LlamaCommit; got $ActualCommit."
}

New-Item -ItemType Directory -Force -Path $AndroidJniLibs | Out-Null

# One library per CPU level. The app picks the fastest one the phone supports.
$Variants = @(
    @{ Suffix = ""; Arch = "" },
    @{ Suffix = "_dotprod"; Arch = "armv8.2-a+dotprod+fp16" },
    @{ Suffix = "_i8mm"; Arch = "armv8.2-a+dotprod+fp16+i8mm" }
)
foreach ($Variant in $Variants) {
    $Suffix = $Variant.Suffix
    $BuildDir = Join-Path $RepoRoot "build/native-android/$Abi$Suffix"
    cmake -S $NativeSource -B $BuildDir "-DCMAKE_BUILD_TYPE=$BuildType" "-DCMAKE_TOOLCHAIN_FILE=$Toolchain" "-DANDROID_ABI=$Abi" "-DANDROID_PLATFORM=$AndroidPlatform" "-DOFFAI_LIBRARY_SUFFIX=$Suffix" "-DGGML_CPU_ARM_ARCH=$($Variant.Arch)"
    if ($LASTEXITCODE -ne 0) { throw "CMake configuration failed with exit code $LASTEXITCODE." }

    cmake --build $BuildDir --config $BuildType --target offai_native --parallel
    if ($LASTEXITCODE -ne 0) { throw "Native build failed with exit code $LASTEXITCODE." }

    $Library = Get-ChildItem -Path $BuildDir -Filter "liboffai_native$Suffix.so" -File -Recurse | Select-Object -First 1
    if (-not $Library) { throw "Build completed but liboffai_native$Suffix.so was not found under $BuildDir." }
    Copy-Item -Path $Library.FullName -Destination $AndroidJniLibs -Force
    Write-Host "Packaged native library: $($Library.Name)"
}
Write-Host "llama.cpp revision: $ActualCommit"
Write-Host "This step does not verify runtime loading or token generation."
