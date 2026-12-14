//
//  MainWindow.Menus.cs
//  FaceNow
//

// Adapted from XmaxSDK XLab WinUI (MIT); see THIRD_PARTY.md and licenses/XmaxSDK-MIT.txt.
using System.ComponentModel;
using System.IO;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Windows.Foundation;
using Windows.Storage.Pickers;
using Windows.System;
using FaceNow.Windows.Studio.ViewModels;
using FaceNow.App.Controls;
using FaceNow.App.Platform;
using Xmax.SDK;

namespace FaceNow.App;

public sealed partial class MainWindow
{
    // Filter by container here. The SDK checks the actual video and audio tracks.
    private static readonly string[] VideoFileExtensions =
    [
        ".mp4", ".m4v", ".mp4v", ".mpv4", ".mov", ".qt", ".f4v", ".lrv",
        ".mkv", ".webm", ".avi", ".divx", ".wmv", ".asf",
        ".3gp", ".3gpp", ".3g2", ".3gp2", ".3gpp2",
        ".mpg", ".mpeg", ".mpe", ".m2p", ".vob", ".mod",
        ".ts", ".m2t", ".mts", ".m2ts", ".tod"
    ];

    private readonly List<Popup> popups = [];
    private TextBox? apiKeyInput;
    private bool videoFilePickerOpen;
    private Action<string>? setKeyInput;

    internal Popup? KeyPopup { get; private set; }

    private Popup OpenPopup(
        FrameworkElement target,
        FrameworkElement content,
        double width,
        double padding = 10,
        bool? above = false,
        double cornerRadius = 12,
        string background = "#FFFFFF",
        string border = "#E5E7EB",
        bool centerOnTarget = false
    )
    {
        ClosePopups();
        var surface = new Border
        {
            Width = width,
            Background = Theme.Brush(background),
            BorderBrush = Theme.Brush(border),
            BorderThickness = new(1),
            CornerRadius = new(cornerRadius),
            Padding = new(padding),
            Child = content
        };
        surface.Measure(new Size(width, double.PositiveInfinity));
        var popup = new Popup
        {
            Child = surface,
            IsLightDismissEnabled = true,
            XamlRoot = root.XamlRoot
        };
        double horizontalOffset = target.ActualWidth - width;
        var anchor = target.TransformToVisual(root).TransformPoint(new Point(
            centerOnTarget ? horizontalOffset / 2 : horizontalOffset, 0));
        double below = anchor.Y + target.ActualHeight + 8;
        double height = surface.DesiredSize.Height;
        bool placeAbove = above ?? (below + height > root.ActualHeight - 8);
        popup.HorizontalOffset = Math.Clamp(anchor.X, 8, Math.Max(8, root.ActualWidth - width - 8));
        double top = placeAbove ? Math.Max(8, anchor.Y - height - 8) : below;
        popup.VerticalOffset = above.HasValue ? top : Math.Clamp(
            top,
            8,
            Math.Max(
            8,
            root.ActualHeight - height - 8
        )
        );
        popups.Add(popup);
        popup.IsOpen = true;
        return popup;
    }

    private void ClosePopups()
    {
        foreach (var popup in popups)
            popup.IsOpen = false;
        popups.Clear();
    }

    private void OpenCameras()
    {
        var list = new StackPanel { Spacing = 2 };
        foreach (var camera in Model.Cameras)
        {
            var button = CreateInputPickerRow(camera.Name, Model.SelectedCamera?.Id == camera.Id);
            button.Click += (_, _) =>
            {
                Model.SelectCamera(camera);
                ClosePopups();
            };
            list.Children.Add(button);
        }
        if (Model.Cameras.Count == 0)
            list.Children.Add(Theme.Text("No cameras found", 12, "#6B7380"));
        OpenPopup(cameraButton, list, 276, 8);
    }

    private static Button CreateInputPickerRow(
        string label,
        bool selected
    )
    {
        var row = new Grid();
        row.ColumnDefinitions.Add(new());
        row.ColumnDefinitions.Add(new()
        {
            Width = new(22)
        });
        var text = Theme.RawText(label, 12, selected ? "#2F46E2" : "#111318");
        text.FontFamily = new("Microsoft YaHei UI");
        text.TextTrimming = TextTrimming.CharacterEllipsis;
        row.Children.Add(text);
        if (selected)
        {
            var check = Theme.Text("✓", 12, "#2F46E2");
            check.FontFamily = new("Segoe UI Symbol");
            check.HorizontalAlignment = HorizontalAlignment.Right;
            Grid.SetColumn(check, 1);
            row.Children.Add(check);
        }
        var button = new Button
        {
            Template = Theme.ButtonTemplate,
            Content = row,
            Height = 34,
            HorizontalAlignment = HorizontalAlignment.Stretch,
            HorizontalContentAlignment = HorizontalAlignment.Stretch,
            Padding = new(8, 0, 8, 0),
            CornerRadius = new(8),
            BorderThickness = new(0),
            Background = Theme.Brush(selected ? "#EEF1FF" : "#00FFFFFF")
        };
        AutomationProperties.SetName(button, label);
        if (selected)
            AutomationProperties.SetItemStatus(button, AppText.Get("Selected"));
        return button;
    }

    private static string ModelName(
        RealtimeModel model
    ) => model.DisplayName.Replace('-', ' ');

    private void OpenModels()
    {
        var list = new StackPanel { Spacing = 2 };
        foreach (var model in Enum.GetValues<RealtimeModel>())
        {
            var button = CreateInputPickerRow(ModelName(model), model == Model.SelectedModel);
            button.Click += (_, _) =>
            {
                Model.SelectModel(model);
                ClosePopups();
            };
            list.Children.Add(button);
        }
        OpenPopup(modelButton, list, 180, 7);
    }

    private void OpenKey()
    {
        if (accountRepository is not null)
        {
            DispatcherQueue.TryEnqueue(async () => await OpenGenerationKeysAsync());
            return;
        }
        var stack = new StackPanel { Spacing = 12 };
        apiKeyInput = new TextBox
        {
            Text = Model.ApiKey,
            PlaceholderText = AppText.Get("API Key"),
            IsSpellCheckEnabled = false,
            IsTextPredictionEnabled = false,
            FontFamily = Theme.Font,
            FontSize = 14,
            Padding = new(12, 9, 12, 9),
            Background = Theme.Brush("#F7F8FA"),
            Foreground = Theme.Brush("#111318"),
            BorderBrush = Theme.Brush("#E5E7EB"),
            BorderThickness = new(1),
            CornerRadius = new(10)
        };
        apiKeyInput.Resources["TextControlBorderThemeThicknessFocused"] = new Thickness(1);
        apiKeyInput.Resources["TextControlBorderBrushFocused"] = Theme.Brush("#2F46E2");
        apiKeyInput.Resources["TextControlBackgroundFocused"] = Theme.Brush("#F7F8FA");
        apiKeyInput.Resources["TextControlPlaceholderForeground"] = Theme.Brush("#9CA3AF");
        var input = apiKeyInput;
        string? ignoredText = Model.ApiKey;
        setKeyInput = value =>
        {
            ignoredText = value;
            input.Text = value;
        };
        AutomationProperties.SetName(apiKeyInput, "API Key input");
        apiKeyInput.TextChanged += (_, _) =>
        {
            string value = input.Text;
            bool programmatic = ignoredText == value;
            ignoredText = null;
            Model.ApiKey = value;
            if (!programmatic && !settingApiKey && !Model.IsPreview)
                try
                {
                    apiKeyStore?.Save(Model.ApiKey);
                }
                catch (Win32Exception error)
                {
                    Model.ReportError(error);
                }
        };
        apiKeyInput.KeyDown += (_, args) =>
        {
            if (args.Key is VirtualKey.Enter or VirtualKey.Escape)
            {
                ClosePopups();
                args.Handled = true;
            }
        };
        stack.Children.Add(apiKeyInput);
        var help = Theme.Text("", 12, "#6B7380");
        help.Margin = new(2, 0, 2, 0);
        help.Inlines.Add(new Microsoft.UI.Xaml.Documents.Run { Text = AppText.Get("Get an API key from the ") });
        help.Inlines.Add(LinkInline("Xmax Open Platform", "https://platform.xmaxsi.com/api-keys", "#2F46E2"));
        help.Inlines.Add(new Microsoft.UI.Xaml.Documents.Run { Text = AppText.Get(".") });
        stack.Children.Add(help);
        KeyPopup = OpenPopup(keyButton, stack, 316, 16);
        DispatcherQueue.TryEnqueue(() => apiKeyInput.Focus(FocusState.Programmatic));
    }

    internal void SetApiKey(
        string key
    )
    {
        settingApiKey = true;
        try
        {
            Model.ApiKey = key;
            setKeyInput?.Invoke(key);
        }
        finally
        {
            settingApiKey = false;
        }
    }

    private void LoadApiKey(
        string? overrideKey
    )
    {
        try
        {
            SetApiKey(!string.IsNullOrWhiteSpace(overrideKey) ? overrideKey : apiKeyStore?.Load() ?? "");
        }
        catch (Win32Exception error)
        {
            Model.ReportError(error);
        }
    }

    private async Task ChooseUploadAsync()
    {
        if (Model.IsPreview)
        {
            Model.ReportError(new InvalidOperationException("Reference uploads require a live session."));
            return;
        }
        try
        {
            if (await PickReferencePathAsync() is { } path)
                await Model.UploadReferenceAsync(path);
        }
        catch (Exception error)
        {
            Model.ReportError(error);
        }
    }

    private async Task<bool> ChooseHomeReferenceAsync(
        string mode
    )
    {
        if (Model.IsPreview || !Model.CanChooseHomeReference)
            return false;
        try
        {
            if (await PickReferencePathAsync() is { } path && !closing && accountRepository?.CanAccessHome != false)
                return await Model.UploadHomeReferenceAsync(path, mode, Model.Prompt);
        }
        catch (Exception error)
        {
            if (!closing)
                Model.ReportError(error);
        }
        return false;
    }

    private async Task ChooseVideoFileAsync()
    {
        if (!videoFileButton.IsEnabled)
            return;
        videoFilePickerOpen = true;
        videoFileButton.IsEnabled = false;
        try
        {
            string? path = await PickLocalFileAsync(PickerLocationId.VideosLibrary, VideoFileExtensions);
            if (!string.IsNullOrEmpty(path) && !closing && accountRepository?.HasVerifiedSession != false)
            {
                string fileName = Path.GetFileName(path);
                ToolTipService.SetToolTip(videoFileButton, fileName);
                AutomationProperties.SetItemStatus(videoFileButton, fileName);
                await Model.StartVideoFileAsync(path);
            }
        }
        catch (Exception error)
        {
            if (!closing)
                Model.ReportError(error);
        }
        finally
        {
            videoFilePickerOpen = false;
            if (!closing)
                videoFileButton.IsEnabled = StartButton.IsEnabled && !Model.IsPreview;
        }
    }

    private Task<string?> PickReferencePathAsync() =>
        PickLocalFileAsync(PickerLocationId.PicturesLibrary, ".jpg", ".jpeg", ".png", ".webp", ".bmp");

    private async Task<string?> PickLocalFileAsync(
        PickerLocationId startLocation,
        params string[] extensions
    )
    {
        var picker = new FileOpenPicker { SuggestedStartLocation = startLocation };
        foreach (string extension in extensions)
            picker.FileTypeFilter.Add(extension);
        WinRT.Interop.InitializeWithWindow.Initialize(
            picker,
            WinRT.Interop.WindowNative.GetWindowHandle(this)
        );
        return (await picker.PickSingleFileAsync())?.Path;
    }

    private async Task SelectReferenceAsync(
        ReferenceItem item
    )
    {
        try
        {
            if (item.LocalPath is not null && item.ReferenceUrl.Length == 0)
                await Model.UploadReferenceAsync(item.LocalPath, item);
            else
                await Model.SelectReferenceAsync(item);
        }
        catch (Exception error)
        {
            Model.ReportError(error);
        }
    }
}
