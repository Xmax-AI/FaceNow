[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$CameraBuildRoot,
    [ValidateSet('x64','arm64','directshow-x64')][string[]]$Architectures = @('x64','arm64','directshow-x64'),
    [string]$PayloadCameraDirectory,
    [switch]$Record
)

$ErrorActionPreference = 'Stop'
$repo = (Get-Item -LiteralPath (Split-Path -Parent $PSScriptRoot)).FullName.TrimEnd([char]'\', [char]'/')
$sources = @(
    Get-Item -LiteralPath "$repo/native/CameraControl.cpp","$repo/native/CameraPlaceholder.h","$repo/native/CameraPlaceholder.rc",
        "$repo/native/FrameProtocol.h","$repo/native/Identity.h","$repo/native/MicrophoneName.h","$repo/assets/FaceNowCameraPlaceholder.png",
        "$repo/scripts/build-camera.ps1","$repo/scripts/build-directshow-prototype.ps1"
    Get-ChildItem -LiteralPath "$repo/native/CameraSource","$repo/native/DirectShow","$repo/native/third_party/wil" -Recurse -File |
        Where-Object Extension -in '.cpp','.h','.def'
)
$sourceEntries = foreach ($source in ($sources | Sort-Object FullName)) {
    $path = $source.FullName.Substring($repo.Length + 1).Replace('\','/')
    "$path $((Get-FileHash -LiteralPath $source.FullName).Hash)"
}
$inputStream = [IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($sourceEntries -join [char]10))
try {
    $sourceHash = (Get-FileHash -InputStream $inputStream).Hash
}
finally {
    $inputStream.Dispose()
}

foreach ($architecture in $Architectures) {
    $directory = Join-Path $CameraBuildRoot $architecture
    $manifest = Join-Path $directory 'camera-build.sha256'
    $rebuild = "Build the camera components from the current checkout with scripts/build-camera.ps1 -BuildRoot '$CameraBuildRoot'."
    if (!$Record -and !(Test-Path -LiteralPath $manifest -PathType Leaf)) {
        throw "Camera build manifest missing for $architecture. $rebuild"
    }
    $files = @('FaceNow.CameraControl.exe','FaceNow.CameraSource.dll')
    if ($architecture -eq 'directshow-x64') { $files += 'LICENSE' }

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
    $expected = (@("source $sourceHash") + $entries) -join [char]10
    if ($Record) {
        [IO.File]::WriteAllText($manifest, $expected)
    }
    elseif ((Get-Content -LiteralPath $manifest -Raw) -cne $expected) {
        throw "Camera source or binaries changed for $architecture. $rebuild"
    }
}
