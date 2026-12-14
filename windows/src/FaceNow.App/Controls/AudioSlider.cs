//
//  AudioSlider.cs
//  FaceNow
//

using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Markup;

namespace FaceNow.App.Controls;

internal static class AudioSlider
{
    // Keep the native Slider parts so pointer, keyboard, and automation use the same range.
    private static readonly ControlTemplate TrackTemplate = (ControlTemplate)XamlReader.Load("""
        <ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
                         xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Slider">
            <Grid x:Name="SliderContainer" Background="Transparent">
                <Grid x:Name="HorizontalTemplate">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto" />
                        <ColumnDefinition Width="Auto" />
                        <ColumnDefinition Width="*" />
                    </Grid.ColumnDefinitions>
                    <Rectangle Grid.ColumnSpan="3" Height="6" RadiusX="3" RadiusY="3" Fill="{TemplateBinding Background}" />
                    <Rectangle x:Name="HorizontalDecreaseRect" Height="6" RadiusX="3" RadiusY="3" Fill="{TemplateBinding Foreground}" />
                    <Thumb x:Name="HorizontalThumb" Grid.Column="1" Width="18" Height="18" AutomationProperties.AccessibilityView="Raw">
                        <Thumb.Template>
                            <ControlTemplate TargetType="Thumb">
                                <Ellipse Fill="White" Stroke="#2F46E2" StrokeThickness="1.5" />
                            </ControlTemplate>
                        </Thumb.Template>
                    </Thumb>
                </Grid>
            </Grid>
        </ControlTemplate>
        """);

    internal static Slider Create(int minimum, int maximum, int largeChange) => new()
    {
        Template = TrackTemplate,
        Minimum = minimum,
        Maximum = maximum,
        StepFrequency = 1,
        LargeChange = largeChange,
        Height = 26,
        MinHeight = 0,
        IsThumbToolTipEnabled = false,
        Background = Theme.Brush("#D6D9E2"),
        Foreground = Theme.Brush("#2F46E2")
    };
}
