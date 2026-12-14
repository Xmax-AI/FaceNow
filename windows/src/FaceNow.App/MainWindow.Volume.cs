//
//  MainWindow.Volume.cs
//  FaceNow
//

using FaceNow.App.Controls;
using FaceNow.Windows.Studio.ViewModels;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Windows.System;

namespace FaceNow.App;

public sealed partial class MainWindow
{
    private const string MonitoringVolume = "Monitoring Volume";
    private const string MonitoringHint = "Only affects local playback. Virtual microphone output is unchanged.";
    private readonly ToolbarButton volumeButton = new(ToolbarButtonRole.Toggle, ToolbarButtonTone.Accent)
    {
        Glyph = "muted",
        Visibility = Visibility.Collapsed
    };
    private Popup? volumePopup;

    private void BindPlaybackVolume()
    {
        AutomationProperties.SetName(volumeButton, AppText.Get(MonitoringVolume));
        ToolTipService.SetToolTip(volumeButton, AppText.Get(MonitoringVolume));
        volumeButton.Click += async (_, _) => await OpenVolumeAsync();
        root.SizeChanged += (_, _) => { if (volumePopup?.IsOpen == true) ClosePopups(); };
    }

    private void RefreshPlaybackVolume()
    {
        var volume = Model.AdjustableVolume;
        volumeButton.Visibility = volume is null ? Visibility.Collapsed : Visibility.Visible;
        if (volume is null)
            return;
        ShowPlaybackVolume(volume.Percent);
        _ = ReadPlaybackVolumeAsync(volume);
    }

    private void ShowPlaybackVolume(int? percent)
    {
        volumeButton.Glyph = percent switch { > 50 => "volume", > 0 => "volumeLow", _ => "muted" };
        volumeButton.IsSelected = percent > 0;
        AutomationProperties.SetItemStatus(volumeButton, percent is null ? "" : $"{percent}%");
    }

    private async Task ReadPlaybackVolumeAsync(RemotePlaybackVolume volume)
    {
        try
        {
            await volume.RefreshAsync();
            if (volume == Model.AdjustableVolume)
                ShowPlaybackVolume(volume.Percent);
        }
        catch (Exception error)
        {
            if (volume == Model.AdjustableVolume && !closing)
                Model.ReportError(error);
        }
    }

    private async Task OpenVolumeAsync()
    {
        if (volumePopup?.IsOpen == true)
        {
            ClosePopups();
            return;
        }
        if (Model.AdjustableVolume is not { } volume)
            return;

        var title = Theme.Text(MonitoringVolume, 14);
        title.FontWeight = Microsoft.UI.Text.FontWeights.SemiBold;
        var value = Theme.Text(volume.Percent is int level ? $"{level}%" : "—", 14, "#2F46E2");
        value.FontWeight = Microsoft.UI.Text.FontWeights.Medium;
        value.HorizontalAlignment = HorizontalAlignment.Right;
        var detail = Theme.Text(MonitoringHint, 12, "#6B7380");
        title.FontFamily = value.FontFamily = detail.FontFamily = new("Segoe UI");
        detail.TextWrapping = TextWrapping.Wrap;
        detail.Margin = new(0, 8, 0, 0);
        var slider = AudioSlider.Create(0, 100, 10);
        slider.Height = 24;
        slider.Margin = new(0, 10, 0, 0);
        slider.Value = volume.Percent ?? 0;
        slider.IsEnabled = false;
        AutomationProperties.SetName(slider, title.Text);
        AutomationProperties.SetHelpText(slider, detail.Text);
        var content = new StackPanel
        {
            Children = { new Grid { Children = { title, value } }, slider, detail }
        };
        content.KeyDown += (_, args) =>
        {
            if (args.Key != VirtualKey.Escape)
                return;
            ClosePopups();
            volumeButton.Focus(FocusState.Programmatic);
            args.Handled = true;
        };
        // 260 content + 16 padding and a one-pixel border on each side.
        var popup = volumePopup = OpenPopup(volumeButton, content, 294, 16, above: null, cornerRadius: 16, centerOnTarget: true);
        await ReadPlaybackVolumeAsync(volume);
        if (!popup.IsOpen || volume != Model.AdjustableVolume)
            return;
        if (volume.Percent is not int initial)
        {
            popup.IsOpen = false;
            return;
        }

        // Attaching after initialization keeps opening the popover read-only, even for fractional SDK defaults.
        slider.Value = initial;
        value.Text = $"{initial}%";
        slider.IsEnabled = true;
        slider.ValueChanged += async (_, args) =>
        {
            if (!popup.IsOpen || volume != Model.AdjustableVolume)
                return;
            int percent = (int)Math.Round(args.NewValue);
            value.Text = $"{percent}%";
            ShowPlaybackVolume(percent);
            try
            {
                await volume.SetAsync(percent);
            }
            catch (Exception error)
            {
                if (volume != Model.AdjustableVolume || closing)
                    return;
                ShowPlaybackVolume(volume.Percent);
                if (volumePopup?.IsOpen == true)
                    volumePopup.IsOpen = false;
                Model.ReportError(error);
            }
        };
        DispatcherQueue.TryEnqueue(() => { if (popup.IsOpen) slider.Focus(FocusState.Programmatic); });
    }
}
