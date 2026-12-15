[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$CameraBuildRoot)

# Mutate only private copies. Never rebuild or re-record the inputs under test.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$root = Join-Path ([IO.Path]::GetTempPath()) ('FaceNow-CameraCheck-' + [Guid]::NewGuid().ToString('N'))
$check = Join-Path $root 'scripts/camera-build-manifest.ps1'
$cache = Join-Path $root 'build'
$targets = @('directshow-x64','directshow-x86','x64','arm64')

function Test-Invalidation([string]$Path, [string[]]$Invalid) {
    $file = Join-Path $root $Path
    $before = [IO.File]::ReadAllBytes($file)
    try {
        [IO.File]::AppendAllText($file, 'changed')
        foreach ($target in $targets) {
            $rejected = $false
            try { & $check -CameraBuildRoot $cache -Architectures $target }
            catch {
                if ($_.Exception.Message -notlike "Camera source or binaries changed for $target.*") { throw }
                $rejected = $true
            }
            if ($rejected -ne ($Invalid -contains $target)) { throw "Incorrect invalidation of $target for $Path." }
        }
        "PASS $Path invalidates only $($Invalid -join ', ')"
    } finally {
        [IO.File]::WriteAllBytes($file, $before)
    }
}

& "$PSScriptRoot/camera-build-manifest.ps1" -CameraBuildRoot $CameraBuildRoot
New-Item -ItemType Directory -Path $root | Out-Null
try {
    New-Item -ItemType Directory -Path "$root/scripts","$root/assets" | Out-Null
    Copy-Item -LiteralPath "$repo/native" -Destination $root -Recurse
    Copy-Item -LiteralPath "$repo/assets/FaceNowCameraPlaceholder.png" -Destination "$root/assets"
    foreach ($script in 'camera-build-manifest.ps1','build-mediafoundation-camera.ps1','build-directshow-prototype.ps1') {
        Copy-Item -LiteralPath "$PSScriptRoot/$script" -Destination "$root/scripts"
    }
    foreach ($target in $targets) {
        $out = New-Item -ItemType Directory -Path "$cache/$target" -Force
        $files = @('FaceNow.CameraSource.dll','FaceNow.CameraControl.exe','camera-build.sha256')
        if ($target -like 'directshow-*') { $files += 'LICENSE' }
        foreach ($file in $files) {
            Copy-Item -LiteralPath "$CameraBuildRoot/$target/$file" -Destination $out.FullName
        }
    }
    & $check -CameraBuildRoot $cache
    Test-Invalidation 'native/DirectShow/CameraFilter.cpp' @('directshow-x64','directshow-x86')
    Test-Invalidation 'scripts/build-directshow-prototype.ps1' @('directshow-x64','directshow-x86')
    Test-Invalidation 'native/CameraSource/SimpleMediaStream.cpp' @('x64','arm64')
    Test-Invalidation 'scripts/build-mediafoundation-camera.ps1' @('x64','arm64')
    Test-Invalidation 'native/CameraSource/FramePipe.h' $targets
    Test-Invalidation 'native/CameraPlaceholder.h' $targets
    Test-Invalidation 'build/directshow-x86/FaceNow.CameraSource.dll' @('directshow-x86')
    Test-Invalidation 'build/arm64/FaceNow.CameraControl.exe' @('arm64')
    & $check -CameraBuildRoot $cache
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
