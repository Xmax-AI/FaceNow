[CmdletBinding()]
param(
    [string]$BuildRoot = 'C:\dev\FaceNow-camera',
    [string]$VisualStudio = 'C:\dev\VisualStudio2022',
    [string]$DirectShowBaseClasses = '',
    [ValidateSet('x64','arm64')][string[]]$Architectures = @('x64','arm64'),
    [ValidateSet('All','DirectShow','MediaFoundation')][string]$Backend = 'All'
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ($Backend -eq 'DirectShow' -and $Architectures -notcontains 'x64') {
    throw 'The Windows 10 DirectShow backend requires an x64 OS. It builds both x64 and x86 clients.'
}
if ($Backend -ne 'MediaFoundation' -and $Architectures -contains 'x64') {
    if (!$DirectShowBaseClasses) { $DirectShowBaseClasses = Join-Path $repo '.build/directshow-prototype/baseclasses' }
    if (!(Test-Path -LiteralPath "$DirectShowBaseClasses/streams.h") -or !(Test-Path -LiteralPath "$DirectShowBaseClasses/LICENSE")) {
        throw 'Pass -DirectShowBaseClasses pointing to the Microsoft DirectShow BaseClasses source directory with its MIT LICENSE. See native/DirectShow/README.md.'
    }
    foreach ($target in 'x64','x86') {
        $folder = "directshow-$target"
        & "$PSScriptRoot/build-directshow-prototype.ps1" -Production -Architecture $target -BaseClasses $DirectShowBaseClasses -VisualStudio $VisualStudio -BuildRoot (Join-Path $BuildRoot $folder)
        & "$PSScriptRoot/camera-build-manifest.ps1" -CameraBuildRoot $BuildRoot -Architectures $folder -Record
    }
}
if ($Backend -ne 'DirectShow') {
    & "$PSScriptRoot/build-mediafoundation-camera.ps1" -BuildRoot $BuildRoot -VisualStudio $VisualStudio -Architectures $Architectures
}
