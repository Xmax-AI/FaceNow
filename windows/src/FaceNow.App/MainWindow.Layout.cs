//
//  MainWindow.Layout.cs
//  FaceNow
//

// Adapted from XmaxSDK XLab WinUI (MIT); see THIRD_PARTY.md and licenses/XmaxSDK-MIT.txt.
using System.Collections.ObjectModel;
using System.Text.RegularExpressions;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Media;
using FaceNow.Windows.Studio.ViewModels;
using FaceNow.App.Controls;
using FaceNow.App.User;

namespace FaceNow.App;

public sealed partial class MainWindow
{
    private const string SourceRepositoryUrl = "https://github.com/Xmax-AI/FaceNow";

    private static readonly (string Mode, string Label)[] ReferenceCategories =
    [
        ("charx", "Character Swap"),
        ("clothx", "Virtual Try-On"),
        ("vibex", "Style Transfer"),
        ("dimx", "Virtual Summon")
    ];

    private void BuildUi()
    {
        scroller.Content = page;
        root.Children.Add(scroller);
        foreach (var element in new UIElement[] { header, landing, workspace, footer, previewFooter })
            page.Children.Add(element);
        previewFooter.TextAlignment = TextAlignment.Center;
        BuildHeader();
        BuildLanding();
        BuildGenerationWorkspace();
        BuildFooter();
        root.Children.Add(toast);
    }

    private void BuildHeader()
    {
        var branding = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            HorizontalAlignment = HorizontalAlignment.Left,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new(-8, HeaderTopInset, 0, 0)
        };
        brandName.FontFamily = new("Segoe UI");
        brandName.FontWeight = Microsoft.UI.Text.FontWeights.SemiBold;
        brandName.VerticalAlignment = VerticalAlignment.Center;
        branding.Children.Add(brand);
        branding.Children.Add(brandName);
        branding.Children.Add(previewBadge);
        header.Children.Add(branding);
        foreach (var button in new[] { homeVirtualCamera, modelButton, keyButton })
            homeControls.Children.Add(button);
        homeControls.VerticalAlignment = sessionControls.VerticalAlignment = VerticalAlignment.Top;
        header.Children.Add(homeControls);
        header.Children.Add(sessionControls);
        foreach (var element in new UIElement[] { statisticsButton, volumeButton, elapsed, stopButton })
            sessionControls.Children.Add(element);
        BindMicrophones();
        BindPlaybackVolume();
        homeVirtualCamera.Click += (_, _) => OpenVirtualCameraSettings(homeVirtualCamera);
        AutomationProperties.SetName(cameraButton, AppText.Get("Select Camera"));
        AutomationProperties.SetName(keyButton, AppText.Get("API Key"));
        AutomationProperties.SetName(modelButton, AppText.Get("Generation model"));
        ToolTipService.SetToolTip(modelButton, AppText.Get("Generation model"));
        AutomationProperties.SetName(StartButton, AppText.Get("Start Camera"));
        ToolTipService.SetToolTip(keyButton, AppText.Get("API Key"));
        cameraButton.Click += (_, _) => OpenCameras();
        modelButton.Click += (_, _) => OpenModels();
        keyButton.Click += (_, _) => OpenKey();
        statisticsButton.Click += (_, _) => Model.StatisticsVisible = !Model.StatisticsVisible;
        stopButton.Click += async (_, _) =>
        {
            try
            {
                await Model.StopAsync();
            }
            catch (Exception error)
            {
                Model.ReportError(error);
            }
        };
    }

    private void BuildLanding()
    {
        StartButton.Click += (_, _) => Model.StartCommand.Execute(null);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        title.TextAlignment = TextAlignment.Center;
        title.FontFamily = LoginTypography.Font;
        title.FontWeight = Microsoft.UI.Text.FontWeights.Medium;
        title.CharacterSpacing = -30;
        landing.Children.Add(title);
        landingStage.Children.Add(new CheckerboardSurface());
        var actions = new StackPanel
        {
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center
        };
        var startHost = new Grid { HorizontalAlignment = HorizontalAlignment.Center };
        var startShadow = new Grid { IsHitTestVisible = false };
        _ = new LoginShadow(
            startShadow,
            () => (float)(StartButton.Height / 2),
            Theme.Brush("#2F46E2").Color,
            15,
            10,
            .35f
        );
        Theme.Bind(startShadow, UIElement.OpacityProperty, nameof(StartButton.Opacity), StartButton);
        startHost.Children.Add(startShadow);
        startHost.Children.Add(StartButton);
        string videoFileLabel = AppText.Get("Video file");
        AutomationProperties.SetName(videoFileButton, videoFileLabel);
        ToolTipService.SetToolTip(videoFileButton, videoFileLabel);
        videoFileButton.Click += async (_, _) => await ChooseVideoFileAsync();
        actions.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 10,
            HorizontalAlignment = HorizontalAlignment.Center,
            Children = { startHost, videoFileButton }
        });
        var inputPickers = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 10,
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new(0, 16, 0, 0)
        };
        inputPickers.Children.Add(cameraButton);
        inputPickers.Children.Add(homeMicrophone);
        actions.Children.Add(inputPickers);
        cameraAspect.SelectionChanged += format => Model.SelectedFormat = format;
        cameraRotation.Click += (_, _) => OpenCameraRotation();
        AutomationProperties.SetName(cameraRotation, AppText.Get("Camera rotation"));
        AutomationProperties.SetAutomationId(cameraRotation, "camera_rotation");
        ToolTipService.SetToolTip(cameraRotation, AppText.Get("Camera rotation"));
        actions.Children.Add(new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 10,
            HorizontalAlignment = HorizontalAlignment.Center,
            Margin = new(0, 14, 0, 0),
            Children = { cameraAspect, cameraRotation }
        });
        homeReferences.Margin = new(0, 16, 0, 0);
        homeReferences.ReferenceSelected += Model.SelectHomeReference;
        homeReferences.MoreRequested += OpenHomeReferenceCatalog;
        actions.Children.Add(homeReferences);
        landingStage.Children.Add(actions);
        terms.RequestedTheme = ElementTheme.Dark;
        terms.TextAlignment = TextAlignment.Center;
        terms.TextWrapping = TextWrapping.Wrap;
        terms.HorizontalAlignment = HorizontalAlignment.Center;
        terms.VerticalAlignment = VerticalAlignment.Bottom;
        terms.Margin = new(20, 0, 20, 28);
        const string cameraNotice = "We access your camera and, when enabled, microphone in accordance with our {0} and {1}.";
        foreach (string part in Regex.Split(AppText.Get(cameraNotice), @"(\{[01]\})"))
            terms.Inlines.Add(part switch
            {
                "{0}" => LinkInline(
                    "Terms of Use",
                    "https://platform.xmaxsi.com/docs/resources/terms",
                    "#C3C6CC"
                ),
                "{1}" => LinkInline(
                    "Privacy Policy",
                    "https://platform.xmaxsi.com/docs/resources/privacy",
                    "#C3C6CC"
                ),
                _ => new Run { Text = part }
            });
        landingStage.Children.Add(terms);
        landing.Children.Add(landingStage);
        var openSourceNotice = Theme.Text("FaceNow is now open source. View the code on GitHub", 13, "#6B7380");
        openSourceNotice.HorizontalAlignment = HorizontalAlignment.Center;
        openSourceNotice.TextAlignment = TextAlignment.Center;
        openSourceNotice.TextWrapping = TextWrapping.Wrap;
        openSourceNotice.Margin = new(0, 16, 0, 0);
        landing.Children.Add(openSourceNotice);
    }

    private void BuildGenerationWorkspace()
    {
        ConfigureVideoRow();
        workspace.Children.Add(videoRow);
        BuildSessionAudioControls();
        workspace.Children.Add(sessionAudioControls);
        var tabRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 2 };
        foreach (var (mode, text) in ReferenceCategories.Append(("free", "Custom Prompt")))
        {
            var tab = CreateModeTab(text);
            tab.Click += (_, _) => Model.SelectedMode = mode;
            tabs[mode] = tab;
            tabRow.Children.Add(tab);
        }
        var tabBar = CreateModeTabBar(tabRow);
        tabBar.Margin = new(0, ModeTabsTopSpacing, 0, 28);
        workspace.Children.Add(tabBar);
        workspace.Children.Add(referenceArea);
        foreach (var (mode, _) in ReferenceCategories)
            BuildReferences(mode, Model.References(mode));
        BuildFreePrompt();
    }

    private static Border CreateModeTabBar(
        Panel row
    ) => new()
    {
        HorizontalAlignment = HorizontalAlignment.Center,
        CornerRadius = new(21),
        Background = Theme.Brush("#1A787880"),
        Height = 42,
        Padding = new(4),
        Child = row
    };

    private static Button CreateModeTab(
        string text
    )
    {
        var label = Theme.Text(text, 13.5, "#6B7380");
        label.FontFamily = new("Segoe UI");
        label.FontWeight = Microsoft.UI.Text.FontWeights.Medium;
        var tab = new Button
        {
            Template = Theme.ButtonTemplate,
            Content = label,
            Height = 34,
            Padding = new(22, 0, 22, 0),
            CornerRadius = new(17),
            BorderThickness = new(1)
        };
        AutomationProperties.SetName(tab, label.Text);
        return tab;
    }

    private static void StyleModeTab(
        Button tab,
        bool selected,
        string inactiveColor = "#6B7380"
    )
    {
        tab.Background = Theme.Brush(selected ? "#FFFFFF" : "#00FFFFFF");
        tab.BorderBrush = Theme.Brush(selected ? "#0D000000" : "#00FFFFFF");
        ((TextBlock)tab.Content).Foreground = Theme.Brush(selected ? "#111318" : inactiveColor);
    }

    private void BuildFreePrompt()
    {
        var promptContent = new Grid();
        promptEditor.Margin = new(18, 18, 18, 0);
        promptEditor.Height = 78;
        promptEditor.VerticalAlignment = VerticalAlignment.Top;
        ScrollViewer.SetVerticalScrollBarVisibility(promptEditor, ScrollBarVisibility.Auto);
        promptContent.Children.Add(promptEditor);
        promptEditor.TextChanged += (_, _) => Model.Prompt = promptEditor.Text;
        var freeActions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Bottom,
            Margin = new(0, 0, 12, 12)
        };
        freeUpload.Click += async (_, _) => await ChooseUploadAsync();
        freeActions.Children.Add(freeUpload);
        var freeButton = new Button
        {
            Template = Theme.ButtonTemplate,
            Padding = new(0),
            BorderThickness = new(0),
            Background = Theme.Brush("#E5E7EB"),
            CornerRadius = new(22),
            Content = freeReferenceImage
        };
        RoundedClip.Attach(freeButton, 22);
        freeButton.Click += async (_, _) => { if (Model.FreeReference is { } item) await SelectReferenceAsync(item); };
        freeReferenceHost.Children.Add(freeButton);
        freeReferenceHost.Children.Add(freeReferenceUploadOverlay);
        freeReferenceHost.Children.Add(freeReferenceStatus);
        var remove = new Pill
        {
            Glyph = "close",
            Width = 18,
            Height = 18,
            MinWidth = 18,
            Padding = new(0),
            HorizontalAlignment = HorizontalAlignment.Right,
            VerticalAlignment = VerticalAlignment.Top,
            Margin = new(0, -4, -5, 0)
        };
        AutomationProperties.SetName(remove, "Remove reference");
        remove.Click += (_, _) => Model.RemoveFreeReference();
        freeReferenceHost.Children.Add(remove);
        freeActions.Children.Add(freeReferenceHost);
        submit.Click += (_, _) => Model.SubmitPromptCommand.Execute(null);
        ToolTipService.SetToolTip(submit, AppText.Get("Submit prompt"));
        freeActions.Children.Add(submit);
        promptContent.Children.Add(freeActions);
        freePromptBox.Child = promptContent;
        referenceArea.Children.Add(freePromptBox);
    }

    private static Border MetricBox(
        MetricRow[] rows
    )
    {
        var stack = new StackPanel();
        foreach (var row in rows)
        {
            var grid = new Grid { Height = 17 };
            grid.ColumnDefinitions.Add(new());
            grid.ColumnDefinitions.Add(new()
            {
                Width = GridLength.Auto
            });
            grid.Children.Add(Theme.Text(row.Label, 11, "#E6FFFFFF"));
            var value = Theme.Text("—", 11, "#E6FFFFFF");
            value.FontFamily = new("Segoe UI");
            Theme.Bind(value, TextBlock.TextProperty, nameof(row.Value), row);
            Grid.SetColumn(value, 1);
            grid.Children.Add(value);
            if (row.Label == "Total startup")
                stack.Children.Add(new Border
                {
                    BorderThickness = new(0, 1, 0, 0),
                    BorderBrush = Theme.Brush("#30FFFFFF"),
                    Padding = new(0, 6, 0, 0),
                    Margin = new(0, 4, 0, 0),
                    Child = grid
                });
            else
                stack.Children.Add(grid);
        }
        return new()
        {
            Width = 250,
            CornerRadius = new(10),
            Background = Theme.Brush("#99000000"),
            BorderBrush = Theme.Brush("#1FFFFFFF"),
            BorderThickness = new(1),
            Padding = new(10, 8, 10, 8),
            Margin = new(0, 0, 0, 8),
            Child = stack
        };
    }

    private void BuildReferences(
        string mode,
        ObservableCollection<ReferenceItem> items
    )
    {
        var panel = new CenteredWrapPanel();
        referencePanels[mode] = panel;
        var viewer = new ScrollViewer
        {
            Content = panel,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            HorizontalScrollMode = ScrollMode.Disabled
        };
        referenceScrollers[mode] = viewer;
        referenceArea.Children.Add(viewer);
        void Sync()
        {
            foreach (var item in items)
                if (!ReferenceTiles.ContainsKey(item))
                {
                    var tile = new ReferenceTile(item);
                    tile.Click += async (_, _) => { if (item.IsUpload) await ChooseUploadAsync(); else await SelectReferenceAsync(item); };
                    ReferenceTiles[item] = tile;
                }
            panel.Children.Clear();
            foreach (var item in items)
                panel.Children.Add(ReferenceTiles[item]);
        }
        items.CollectionChanged += (_, _) => Sync();
        Sync();
    }

    private void BuildFooter()
    {
        var links = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 40,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        var appVersion = typeof(App).Assembly.GetName().Version?.ToString(3) ?? "1.0.0";
        var version = Theme.Text("V" + appVersion, 13, "#6B7380");
        version.FontFamily = new("Segoe UI");
        links.Children.Add(version);

        foreach (var (label, url) in new[]
        {
            ("GitHub", SourceRepositoryUrl),
            ("API Platform", "https://platform.xmaxsi.com/")
        })
        {
            var link = Theme.Link(label, () => OpenLink(url));
            if (link.Content is TextBlock text)
                text.FontFamily = LoginTypography.Font;
            AutomationProperties.SetName(link, AppText.Get(label));
            links.Children.Add(link);
        }
        footer.Children.Add(links);
    }

    private static Hyperlink LinkInline(
        string text,
        string url,
        string color
    )
    {
        var link = new Hyperlink
        {
            NavigateUri = new(FaceNow.Core.Product.ProductProfile.Current.ResolveLink(url)),
            Foreground = Theme.Brush(color)
        };
        link.Inlines.Add(new Run { Text = AppText.Get(text) });
        return link;
    }
}
