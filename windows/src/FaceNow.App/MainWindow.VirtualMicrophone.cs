//
//  MainWindow.VirtualMicrophone.cs
//  FaceNow
//

using System.ComponentModel;
using FaceNow.Windows.Studio.ViewModels;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace FaceNow.App;

public sealed partial class MainWindow
{
    private enum MicrophoneAction { Close, Primary, SoundSettings, ApplyName }

    private static bool HasPreferredMicrophoneName(
        string name
    )
    {
        string preferredName = AppText.Get("FaceNow Virtual Microphone");
        return name.Equals(preferredName, StringComparison.Ordinal) ||
            name.StartsWith(preferredName + " (", StringComparison.Ordinal);
    }

    private static string GetMicrophoneInstructions(
        string name
    )
    {
        string instructions = AppText.Format(
            "In your meeting app, select “{0}” as the microphone. Local listening volume does not affect this output. When no audio is available, the microphone outputs silence.",
            name
        );
        if (!HasPreferredMicrophoneName(name))
            instructions += "\n\n" + AppText.Format("Apply the Windows device name “{0}”. Windows will ask for administrator permission.",
                AppText.Get("FaceNow Virtual Microphone"));
        return instructions;
    }

    private static (string Label, string Color) DescribeVirtualMicrophone(
        VirtualMicrophoneState state
    ) => state switch
    {
        VirtualMicrophoneState.Enabled => ("Enabled", "#15803D"),
        VirtualMicrophoneState.Disabled => ("Disabled", "#DC2626"),
        VirtualMicrophoneState.NotInstalled => ("Not Installed", "#D97706"),
        VirtualMicrophoneState.Pending => ("Pending", "#D97706"),
        VirtualMicrophoneState.Failed => ("Error", "#DC2626"),
        _ => ("Checking", "#6B7380")
    };

    private ContentDialog CreateVirtualMicrophoneDialog(
        VirtualMicrophoneState state,
        Action<MicrophoneAction>? choose = null
    )
    {
        string primary = state switch
        {
            VirtualMicrophoneState.NotInstalled => "Install",
            VirtualMicrophoneState.Disabled => "Enable",
            VirtualMicrophoneState.Enabled => "Disable",
            _ => "Recheck Virtual Microphone"
        };
        string description = state switch
        {
            VirtualMicrophoneState.NotInstalled => AppText.Get("Install the VB-CABLE audio driver. Administrator authorization is required. After installation, return here to enable the virtual microphone."),
            VirtualMicrophoneState.Pending => AppText.Get("The audio driver is installed, but Windows has not made the virtual microphone available. Check Sound Settings, then check again."),
            VirtualMicrophoneState.Enabled or VirtualMicrophoneState.Disabled =>
                GetMicrophoneInstructions(Model.VirtualMicrophoneOutputName),
            VirtualMicrophoneState.Failed => AppText.Get("Virtual microphone output failed. Check that VB-CABLE is available."),
            _ => string.Empty
        };
        var buttons = new List<DeviceDialogButton>
        {
            new(primary, "microphone_primary", () => choose?.Invoke(MicrophoneAction.Primary))
        };
        if (!Model.IsPreview && state is (VirtualMicrophoneState.Enabled or VirtualMicrophoneState.Disabled) &&
            !HasPreferredMicrophoneName(Model.VirtualMicrophoneOutputName))
            buttons.Add(new("Apply Device Name", "microphone_apply_name", () => choose?.Invoke(MicrophoneAction.ApplyName)));
        buttons.Add(new("Close Window", "microphone_close", () => choose?.Invoke(MicrophoneAction.Close)));
        buttons.Add(new("Sound Settings", "microphone_sound_settings", () => choose?.Invoke(MicrophoneAction.SoundSettings)));
        return CreateVirtualDeviceDialog("Virtual Microphone", description, buttons, DescribeVirtualMicrophone(state));
    }

    private async Task ShowVirtualMicrophoneSetupAsync(
        FrameworkElement anchor
    )
    {
        var state = Model.VirtualMicrophoneStatus;
        var result = MicrophoneAction.Close;
        var dialog = CreateVirtualMicrophoneDialog(state, choice => result = choice);
        if (!await ShowVirtualDeviceDialogAsync(dialog))
            return;
        try
        {
            if (result == MicrophoneAction.SoundSettings)
                OpenLink("ms-settings:sound");
            if (result == MicrophoneAction.ApplyName)
            {
                await ApplyMicrophoneNameAsync();
                return;
            }
            if (result != MicrophoneAction.Primary)
                return;
            switch (state)
            {
                case VirtualMicrophoneState.Enabled:
                    Model.SetVirtualMicrophoneEnabled(false);
                    break;
                case VirtualMicrophoneState.Disabled:
                    Model.SetVirtualMicrophoneEnabled(true);
                    if (!HasPreferredMicrophoneName(Model.VirtualMicrophoneOutputName))
                        await ApplyMicrophoneNameAsync();
                    break;
                case VirtualMicrophoneState.NotInstalled:
                    OpenLink("https://vb-audio.com/Cable/");
                    break;
                default:
                    await Model.RefreshVirtualMicrophoneAsync(retry: true);
                    if (!closing)
                        OpenVirtualCameraSettings(anchor);
                    break;
            }
        }
        catch (Exception error)
        {
            if (!closing)
                Model.ReportError(error);
        }
    }

    private async Task ApplyMicrophoneNameAsync()
    {
        try
        {
            await virtualCameraOutput.ApplyMicrophoneNameAsync();
        }
        catch (Win32Exception error) when (error.NativeErrorCode == 1223)
        {
            // The microphone remains usable under its current system name.
        }
        await Model.RefreshVirtualMicrophoneAsync();
    }
}
