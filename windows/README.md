# FaceNow for Windows

## Prerequisites

- Windows 10 version 2004 or later (x64), or Windows 11, with Git and PowerShell. Build from a local Windows drive.
- .NET 10 SDK. The required SDK version is recorded in [global.json](global.json).
- Visual Studio or Visual Studio Build Tools with **Desktop development with C++**, the x64, x86 and ARM64 MSVC compilers, and Windows SDK 10.0.26100.0.
- Network access to GitHub Releases and NuGet.org.

<br>

## Get the source code

```powershell
git clone https://github.com/Xmax-AI/FaceNow.git
Set-Location .\FaceNow\windows
```

Run the remaining commands from the `windows` directory.

<br>

## Restore dependencies

```powershell
.\scripts\restore-sdk.ps1
```

This downloads the published Xmax SDK **2.2.1** packages and verifies their SHA-256 checksums against [Directory.Build.props](Directory.Build.props). The app build restores the remaining NuGet packages using [NuGet.Config](NuGet.Config).

<br>

## Build the native video compositor

The compositor adds the FaceNow watermark to generated video. In PowerShell, locate the Visual Studio installation with the x64 C++ tools and build the compositor.

```powershell
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$visualStudio = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
.\scripts\build-media.ps1 -VisualStudio $visualStudio -BuildRoot "$PWD\.build\media"
```

<br>

## Build the native camera components

Windows 10 x64 uses DirectShow camera components for both 32-bit and 64-bit capture apps. Windows 11 uses Media Foundation components matching the OS architecture. The FaceNow app itself runs as x64, with x64 emulation on ARM64 Windows 11.

To build all camera components, provide the Microsoft DirectShow BaseClasses source directory with its MIT `LICENSE`:

```powershell
.\scripts\build-camera.ps1 -Backend All `
  -VisualStudio $visualStudio `
  -DirectShowBaseClasses 'C:\dev\baseclasses' `
  -BuildRoot "$PWD\.build\camera"
.\scripts\test-directshow.ps1 -CameraBuildRoot "$PWD\.build\camera" -VisualStudio $visualStudio
.\scripts\test-camera-build-manifest.ps1 -CameraBuildRoot "$PWD\.build\camera"
```

Use `-Backend DirectShow` or `-Backend MediaFoundation` to rebuild one backend separately. The scripts validate each backend's own sources and compiled files. Changes to shared camera code require both backends to be rebuilt; do not recreate a manifest for stale binaries. The DirectShow tests load the DLLs directly and do not register a system device.

Existing Windows 10 installations that registered only the 64-bit camera need to stop generation, run camera setup again, and restart capture apps after upgrading.

<br>

## Build FaceNow

Use the same compositor for both editions and a separate build directory for each. Run the command for the edition you want to build.

| Edition | Script option | Build directory |
| --- | --- | --- |
| Mainland China | `Domestic` | `.build\domestic` |
| Overseas | `Overseas` | `.build\overseas` |

```powershell
.\scripts\run.ps1 -Edition Domestic -BuildRoot "$PWD\.build\domestic" -MediaDirectory "$PWD\.build\media" -CameraBuildRoot "$PWD\.build\camera" -BuildOnly
.\scripts\run.ps1 -Edition Overseas -BuildRoot "$PWD\.build\overseas" -MediaDirectory "$PWD\.build\media" -CameraBuildRoot "$PWD\.build\camera" -BuildOnly
```

Each command builds a Release x64 app and prints the path to `FaceNow.exe`. The virtual camera helpers are built separately. See the [native camera guide](native/README.md).

In FaceNow, choose a reference and start your camera, or use the video upload button beside **Start Camera** to select a local video. Video input uses the file's dimensions and audio track. The monitoring volume control adjusts local playback without changing virtual microphone output.

<br>

## Run regression checks

```powershell
.\scripts\test-generation.ps1 -Edition Domestic
.\scripts\test-media.ps1 -Edition Domestic -MediaDirectory "$PWD\.build\media" -FullHd
.\scripts\test-accounts.ps1 -Edition Domestic
```

Use `Overseas` to check the other edition. `run.ps1` closes existing FaceNow
instances before launching a new app or a GUI check, and waits for each GUI
check to finish before starting the next one.

<br>

## Build installers

The release scripts build both regional installers and include the published
SDK runtimes, architecture-matched camera components, and dependency notices.
Prepare NSIS 3.12, the Visual C++ redistributable DLLs, the compositor, and all
four native camera builds (`x64`, `arm64`, `directshow-x64`, and `directshow-x86`). The installer
script prepares Microsoft's WebView2 bootstrapper for machines that need it.

```powershell
.\scripts\build-editions.ps1 `
  -BuildRoot 'C:\dev\FaceNow-release-build' `
  -MediaDirectory "$PWD\.build\media" `
  -CameraBuildRoot "$PWD\.build\camera"
```

Use a fresh local `BuildRoot`. The final regional packages and checksums are
written under `.build/releases`. All Windows SDK dependencies come from the
locked public release packages; a local XmaxSDK source checkout is not required.

Native camera builds record a source and binary checksum manifest. Rebuild the
camera components from this checkout before running or packaging FaceNow when
the native source changes; the scripts reject stale or mismatched components.
