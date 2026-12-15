//
//  MainWindow.VirtualDeviceDialog.cs
//  FaceNow
//

using FaceNow.App.Controls;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media.Imaging;

namespace FaceNow.App;

public sealed partial class MainWindow
{
    private ContentDialog? virtualDeviceDialog;

    private sealed record DeviceDialogButton(string Label, string Id, Action? Select = null);

    private async Task<bool> ShowVirtualDeviceDialogAsync(
        ContentDialog dialog
    )
    {
        if (virtualDeviceDialog is not null || closing || Model.Active)
            return false;
        ClosePopups();
        virtualDeviceDialog = dialog;
        try
        {
            await dialog.ShowAsync();
            return !closing && !Model.IsPreview;
        }
        catch (Exception error)
        {
            if (!closing)
                Model.ReportError(error);
            return false;
        }
        finally
        {
            virtualDeviceDialog = null;
        }
    }

    private ContentDialog CreateVirtualDeviceDialog(
        string device,
        string description,
        IReadOnlyList<DeviceDialogButton> buttons,
        (string Label, string Color) headerStatus
    )
    {
        var dialog = new ContentDialog
        {
            XamlRoot = root.XamlRoot,
            Background = Theme.Brush("#00FFFFFF"),
            BorderThickness = new(0),
            Padding = new(0),
            HorizontalContentAlignment = HorizontalAlignment.Center
        };
        AutomationProperties.SetName(dialog, AppText.Get(device));

        var panel = new StackPanel();
        const double horizontalPadding = 16;
        var icon = new Image
        {
            Width = 48,
            Height = 48,
            HorizontalAlignment = HorizontalAlignment.Left,
            Source = new BitmapImage(new Uri("ms-appx:///Assets/FaceNow.png"))
        };
        var title = Theme.Text(device, 14, "#222222");
        title.FontWeight = Microsoft.UI.Text.FontWeights.SemiBold;
        var header = new Grid { ColumnSpacing = 8, Margin = new(2, 0, 6, 16) };
        header.ColumnDefinitions.Add(new() { Width = GridLength.Auto });
        header.ColumnDefinitions.Add(new());
        header.ColumnDefinitions.Add(new() { Width = GridLength.Auto });
        var status = Theme.Text(headerStatus.Label, 13, headerStatus.Color);
        title.HorizontalAlignment = HorizontalAlignment.Left;
        title.TextTrimming = TextTrimming.CharacterEllipsis;
        Grid.SetColumn(title, 1);
        Grid.SetColumn(status, 2);
        header.Children.Add(icon);
        header.Children.Add(title);
        header.Children.Add(status);
        // Keep a gap between the localized title and status, even in longer languages.
        header.Measure(new(double.PositiveInfinity, double.PositiveInfinity));
        double cardWidth = Math.Max(260, Math.Ceiling(header.DesiredSize.Width) + 2 * horizontalPadding + 12);
        panel.Children.Add(header);

        if (description.Length > 0)
        {
            var body = Theme.RawText(description, 13, "#222222");
            body.Margin = new(6, 0, 6, 16);
            body.TextWrapping = TextWrapping.Wrap;
            panel.Children.Add(body);
        }

        var actions = new StackPanel { Spacing = 6 };
        foreach (var action in buttons)
            AddAction(action);
        panel.Children.Add(actions);
        dialog.Content = new Border
        {
            Width = cardWidth,
            Padding = new(horizontalPadding, 20, horizontalPadding, 16),
            CornerRadius = new(28),
            Background = Theme.Brush("#EEEEEE"),
            Child = panel
        };
        dialog.Opened += (_, _) => ((Button)actions.Children[0]).Focus(FocusState.Programmatic);
        dialog.KeyDown += (_, args) =>
        {
            if (args.Key != global::Windows.System.VirtualKey.Escape)
                return;
            args.Handled = true;
            dialog.Hide();
        };
        return dialog;

        void AddAction(
            DeviceDialogButton action
        )
        {
            var button = new Button
            {
                Template = Theme.ButtonTemplate,
                Content = Theme.Text(action.Label, 13, "#222222"),
                Height = 28,
                HorizontalAlignment = HorizontalAlignment.Stretch,
                HorizontalContentAlignment = HorizontalAlignment.Center,
                VerticalContentAlignment = VerticalAlignment.Center,
                Padding = new(0),
                BorderThickness = new(0),
                CornerRadius = new(14),
                Background = Theme.Brush("#DDDDDD")
            };
            AutomationProperties.SetName(button, AppText.Get(action.Label));
            AutomationProperties.SetAutomationId(button, action.Id);
            button.PointerEntered += (_, _) => button.Background = Theme.Brush("#D2D2D2");
            button.PointerExited += (_, _) => button.Background = Theme.Brush("#DDDDDD");
            button.Click += (_, _) =>
            {
                action.Select?.Invoke();
                dialog.Hide();
            };
            actions.Children.Add(button);
        }
    }
}
