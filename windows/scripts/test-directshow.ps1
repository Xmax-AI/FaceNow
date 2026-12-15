[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$CameraBuildRoot,
    [string]$VisualStudio = 'C:\dev\VisualStudio2022',
    [string]$DotNet = 'C:\dev\dotnet\dotnet.exe'
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$dev = Join-Path $VisualStudio 'Common7/Tools/VsDevCmd.bat'
if (!(Test-Path $DotNet)) { $DotNet = (Get-Command dotnet -ErrorAction Stop).Source }
$env:DOTNET_ROOT = Split-Path $DotNet
$build = $CameraBuildRoot.Replace('\','/').TrimEnd('/') + '/relay-tests/'
$project = Join-Path $repo 'tests/FaceNow.CameraRelayTests/FaceNow.CameraRelayTests.csproj'
& $DotNet build $project -c Release '-p:Platform=x64' "-p:FaceNowBuildRoot=$build"
if ($LASTEXITCODE -ne 0) { throw 'Camera publisher build failed.' }
$publisher = Join-Path $build 'bin/FaceNow.CameraRelayTests/x64/Release/net10.0-windows/FaceNow.CameraRelayTests.dll'
foreach ($arch in 'x64','x86') {
    $out = (Get-Item -LiteralPath "$CameraBuildRoot/directshow-$arch").FullName
    $commands = @(
        "@call `"$dev`" -no_logo -arch=$arch -host_arch=x64",
        '@if errorlevel 1 exit /b 1',
        "@cd /d `"$out`"",
        "cl /nologo /std:c++17 /MT /EHsc /O2 /utf-8 /DNOMINMAX `"$repo/native/tests/DirectShowTests.cpp`" /link /OUT:FaceNow.DirectShowTests.exe strmiids.lib ole32.lib"
    )
    [IO.File]::WriteAllLines("$out/test.cmd", $commands, [Text.Encoding]::Default)
    & cmd.exe /c "$out/test.cmd"
    if ($LASTEXITCODE -ne 0) { throw "DirectShow $arch test build failed." }
    foreach ($size in @(@(1920,1080), @(704,1280))) {
        & $DotNet $publisher $out --directshow-local $size[0] $size[1]
        if ($LASTEXITCODE -ne 0) { throw "DirectShow $arch test failed." }
    }
}
