[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$CameraBuildRoot,
    [ValidateSet('x64','arm64','directshow-x64','directshow-x86')][string[]]$Architectures = @('x64','arm64','directshow-x64','directshow-x86'),
    [string]$PayloadCameraDirectory,
    [switch]$Record
)

$ErrorActionPreference = 'Stop'
$repo = (Get-Item -LiteralPath (Split-Path -Parent $PSScriptRoot)).FullName.TrimEnd([char]'\', [char]'/')
# Each backend owns its compiler invocation. The dispatcher only selects targets.
# Both consumers include the same frame pipe, diagnostics, and center-fill code.
function Get-CameraSourceHash([string]$Backend) {
    $sources = @(
        Get-Item -LiteralPath "$repo/native/CameraControl.cpp","$repo/native/CameraPlaceholder.h","$repo/native/CameraPlaceholder.rc",
            "$repo/native/FrameProtocol.h","$repo/native/Identity.h","$repo/native/MicrophoneName.h","$repo/assets/FaceNowCameraPlaceholder.png"
        Get-ChildItem -LiteralPath "$repo/native/third_party/wil" -Recurse -File |
            Where-Object Extension -in '.cpp','.h','.def'
        if ($Backend -eq 'DirectShow') {
            Get-Item -LiteralPath "$repo/scripts/build-directshow-prototype.ps1","$repo/native/CameraSource/FramePipe.h",
                "$repo/native/CameraSource/CenterFill.h","$repo/native/CameraSource/SourceDiagnostics.h"
            Get-ChildItem -LiteralPath "$repo/native/DirectShow" -Recurse -File |
                Where-Object Extension -in '.cpp','.h','.def'
        } else {
            Get-Item -LiteralPath "$repo/scripts/build-mediafoundation-camera.ps1"
            Get-ChildItem -LiteralPath "$repo/native/CameraSource" -Recurse -File |
                Where-Object Extension -in '.cpp','.h','.def'
        }
    )
    $sourceEntries = foreach ($source in ($sources | Sort-Object FullName)) {
        $path = $source.FullName.Substring($repo.Length + 1).Replace('\','/')
        "$path $((Get-FileHash -LiteralPath $source.FullName).Hash)"
    }
    $inputStream = [IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($sourceEntries -join [char]10))
    try { return (Get-FileHash -InputStream $inputStream).Hash }
    finally { $inputStream.Dispose() }
}

$sourceHashes = @{}
foreach ($architecture in $Architectures) {
    $backend = if ($architecture -like 'directshow-*') { 'DirectShow' } else { 'MediaFoundation' }
    if (!$sourceHashes.ContainsKey($backend)) {
        $sourceHashes[$backend] = Get-CameraSourceHash $backend
    }
    $sourceHash = $sourceHashes[$backend]
    $directory = Join-Path $CameraBuildRoot $architecture
    $manifest = Join-Path $directory 'camera-build.sha256'
    $rebuild = "Build the camera components from the current checkout with scripts/build-camera.ps1 -Backend $backend -BuildRoot '$CameraBuildRoot'."
    if (!$Record -and !(Test-Path -LiteralPath $manifest -PathType Leaf)) {
        throw "Camera build manifest missing for $architecture. $rebuild"
    }
    $files = @('FaceNow.CameraControl.exe','FaceNow.CameraSource.dll')
    if ($backend -eq 'DirectShow') { $files += 'LICENSE' }

    $entries = foreach ($file in $files) {
        $hash = (Get-FileHash -LiteralPath (Join-Path $directory $file)).Hash
        if ($PayloadCameraDirectory) {
            $payload = Join-Path $PayloadCameraDirectory "$architecture/$file"
            if ($file -ne 'LICENSE' -and (Get-FileHash -LiteralPath $payload).Hash -ne $hash) {
                throw "Packaged camera component does not match the verified build: $architecture/$file"
            }
        }
        "$file $hash"
    }
    $expected = (@("architecture $architecture","source $sourceHash") + $entries) -join [char]10
    if ($Record) {
        [IO.File]::WriteAllText($manifest, $expected)
    }
    elseif ((Get-Content -LiteralPath $manifest -Raw) -cne $expected) {
        throw "Camera source or binaries changed for $architecture. $rebuild"
    }
}
