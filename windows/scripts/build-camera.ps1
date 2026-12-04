[CmdletBinding()]
param(
    [string]$BuildRoot = 'C:\dev\FaceNow-camera',
    [string]$VisualStudio = 'C:\dev\VisualStudio2022',
    [string]$DirectShowBaseClasses = '',
    [ValidateSet('x64','arm64')][string[]]$Architectures = @('x64','arm64')
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if ($Architectures -contains 'x64') {
    if (!$DirectShowBaseClasses) { $DirectShowBaseClasses = Join-Path $repo '.build/directshow-prototype/baseclasses' }
    if (!(Test-Path -LiteralPath "$DirectShowBaseClasses/streams.h") -or !(Test-Path -LiteralPath "$DirectShowBaseClasses/LICENSE")) {
        throw 'Pass -DirectShowBaseClasses pointing to the Microsoft DirectShow BaseClasses source directory with its MIT LICENSE. See native/DirectShow/README.md.'
    }
    & "$PSScriptRoot/build-directshow-prototype.ps1" -Production -BaseClasses $DirectShowBaseClasses -VisualStudio $VisualStudio -BuildRoot (Join-Path $BuildRoot 'directshow-x64')
    & "$PSScriptRoot/camera-build-manifest.ps1" -CameraBuildRoot $BuildRoot -Architectures directshow-x64 -Record
}
$devcmd = Join-Path $VisualStudio 'Common7/Tools/VsDevCmd.bat'
if (!(Test-Path $devcmd)) { throw 'Pass -VisualStudio with Desktop C++ and ARM64 tools installed.' }
$sdkInclude = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10/Include/10.0.26100.0'
$source = Join-Path $repo 'native/CameraSource'
$files = @('SimpleMediaSource.cpp','SimpleMediaStream.cpp','SimpleFrameGenerator.cpp','VirtualCameraMediaSourceActivate.cpp','dllmain.cpp','winrtCommon.cpp') | ForEach-Object { '"' + (Join-Path $source $_) + '"' }
foreach ($arch in $Architectures) {
    $out = Join-Path $BuildRoot $arch
    New-Item -ItemType Directory -Force $out | Out-Null
    $flags = '/nologo /std:c++17 /utf-8 /EHsc /MT /O2 /DWIN32_LEAN_AND_MEAN /DNOMINMAX /DUNICODE /D_UNICODE /DWINVER=0x0A00 /D_WIN32_WINNT=0x0A00'
    $includes = "/I`"$source`" /I`"$repo/native/third_party/wil`" /I`"$sdkInclude/cppwinrt`""
    $commands = @(
        "@call `"$devcmd`" -no_logo -arch=$arch -host_arch=x64",
        "@cd /d `"$out`"",
        "rc /nologo /I`"$repo/assets`" /fo CameraPlaceholder.res `"$repo/native/CameraPlaceholder.rc`"",
        '@if errorlevel 1 exit /b 1',
        "cl $flags $includes /LD $($files -join ' ') CameraPlaceholder.res /link /DEF:`"$source/VirtualCameraMediaSource.def`" /OUT:FaceNow.CameraSource.dll mf.lib mfplat.lib mfuuid.lib mfsensorgroup.lib windowsapp.lib ole32.lib advapi32.lib crypt32.lib cfgmgr32.lib windowscodecs.lib",
        '@if errorlevel 1 exit /b 1',
        "cl $flags /I`"$repo/native`" `"$repo/native/CameraControl.cpp`" /link /OUT:FaceNow.CameraControl.exe mf.lib mfplat.lib mfuuid.lib mfreadwrite.lib mfsensorgroup.lib ole32.lib advapi32.lib shell32.lib crypt32.lib cfgmgr32.lib propsys.lib",
        '@if errorlevel 1 exit /b 1',
        "cl $flags `"$repo/native/tests/CenterFillTests.cpp`" /link /OUT:FaceNow.FrameScalingTests.exe",
        '@if errorlevel 1 exit /b 1',
        "cl $flags `"$repo/native/tests/WaitingCanvasTests.cpp`" CameraPlaceholder.res /link /OUT:FaceNow.WaitingCanvasTests.exe windowscodecs.lib ole32.lib",
        '@if errorlevel 1 exit /b 1',
        "cl $flags $includes `"$repo/native/tests/FramePipeTests.cpp`" /link /OUT:FaceNow.FramePipeTests.exe mfplat.lib mfuuid.lib ole32.lib advapi32.lib crypt32.lib cfgmgr32.lib",
        '@if errorlevel 1 exit /b 1'
    )
    $batch = Join-Path $out 'build.cmd'
    [IO.File]::WriteAllLines($batch, $commands, [Text.Encoding]::Default)
    & cmd.exe /c $batch
    if ($LASTEXITCODE -ne 0) { throw "Native camera build failed ($arch)." }
    & "$PSScriptRoot/camera-build-manifest.ps1" -CameraBuildRoot $BuildRoot -Architectures $arch -Record
    Write-Output "Built FaceNow camera ($arch): $out"
}
