# FaceNow DirectShow 虚拟摄像头

Windows 10 2004（build 19041）及以上的 x64 系统使用 DirectShow 后端，支持 32 位和 64 位采集客户端。国内版显示为 `FaceNow 虚拟摄像头`，海外版显示为 `FaceNow Virtual Camera`。两版共用同一设备标识，以最近一次设置的名称为准。

在 FaceNow 的「虚拟设备」中设置摄像头时，x64 安装程序请求一次管理员授权，分别注册 x64 和 x86 组件。旧版只注册了 x64 的用户升级后需要停止生成，重新设置一次虚拟摄像头，再重启采集软件。卸载最后一个版本时需要管理员权限来移除两种注册。

设备从当前 Windows 会话的 `FaceNow.DirectShow.<会话 ID>` 读取画面。连接时优先提供 FaceNow 当前发布的尺寸，空闲时默认 1920×1080。客户端可以选择 RGB32、NV12 或 YUY2，帧率范围为 1 到 30 fps。常用尺寸包括 1920×1080、1280×720、640×480 和多种竖屏、方形尺寸。连接期间保持协商好的尺寸，输入比例不同时等比缩放并居中裁切。停止采集后可以重新协商格式。断流或空闲时显示白底居中的 FaceNow 图标，应用关闭时仍可显示。

## 构建与验证

单独构建 Windows 10 后端需要 Visual Studio 的 x64 和 x86 C++ 工具。BaseClasses 目录需包含微软 DirectShow BaseClasses 源码和对应的 MIT `LICENSE`。发布脚本会校验并打包 `directshow-x64`、`directshow-x86` 和许可证。

下面的命令保留现有的 Win11 组件。正式出包前请按[构建说明](../../README.md)校验两个后端。关闭同一会话中的 FaceNow 视频输出，使用 .NET 10 和以下命令进行离线验证。测试程序直接加载两种位数的 DLL，检查横竖屏测试图的格式协商、实际取帧、颜色、方向和停止状态下的格式切换，无需注册设备。

```powershell
.\scripts\build-camera.ps1 -Backend DirectShow -DirectShowBaseClasses C:\dev\baseclasses
.\scripts\test-directshow.ps1 -CameraBuildRoot C:\dev\FaceNow-camera
```

在 Win10 实机上完成国内版设备注册后，还可使用 x64 FFmpeg 检查系统设备枚举和取帧。

```powershell
dotnet run --project .\tests\FaceNow.CameraRelayTests -c Release -- C:\tools\ffmpeg.exe --directshow 1080 1920
```

## 独立原型

`FaceNow.DirectShowPrototype.dll` 将一个独立的 x64 测试摄像头注册到 DirectShow 的视频输入设备列表，设备名为 `FaceNow DirectShow Test`。采集端请求 1280×720、30 fps 的 RGB32 画面时，DLL 通过现有 `FramePipe` 读取同一 Windows 会话下的 FaceNow 帧。没有发布者或画面过期时，DLL 输出灰色占位。现阶段由离线验证程序调用生产 `FramePublisher` 发布测试图。

在 Windows 的仓库根目录，用 Visual Studio x64 C++ 工具构建。`-BaseClasses` 指向 [微软 Windows classic samples 的 DirectShow BaseClasses 源码](https://github.com/microsoft/Windows-classic-samples/tree/434f6002bdf9cf9829406c3ff2b33387982d6168/Samples/Win7Samples/multimedia/directshow/baseclasses)。该源码使用 [MIT 许可证](https://github.com/microsoft/Windows-classic-samples/blob/434f6002bdf9cf9829406c3ff2b33387982d6168/LICENSE)。

```powershell
.\scripts\build-directshow-prototype.ps1 -BaseClasses C:\dev\baseclasses
```

在管理员 PowerShell 里运行下面的注册命令，`ExitCode` 为 `0` 时注册成功。

```powershell
$dll = 'C:\dev\FaceNow-directshow-prototype\FaceNow.DirectShowPrototype.dll'
(Start-Process "$env:SystemRoot\System32\regsvr32.exe" -ArgumentList "/s `"$dll`"" -Wait -PassThru).ExitCode
```

从普通用户的 PowerShell 运行采集验证。需要 .NET 10 SDK 和支持 DirectShow 的 x64 FFmpeg。验证程序发送彩色测试图，从已注册设备采集 12 帧并检查颜色与方向。

```powershell
dotnet run --project .\tests\FaceNow.CameraRelayTests -c Release -- C:\tools\ffmpeg.exe --directshow-prototype
```

关闭测试客户端后，在管理员 PowerShell 里注销测试设备，再移除 DLL。

```powershell
(Start-Process "$env:SystemRoot\System32\regsvr32.exe" -ArgumentList "/s /u `"$dll`"" -Wait -PassThru).ExitCode
```
