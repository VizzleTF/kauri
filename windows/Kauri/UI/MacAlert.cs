using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Effects;
using Kauri.Core;

namespace Kauri.UI;

/// <summary>Alerts drawn as the design system's modal sheet: a surface card with capsule buttons at the bottom right.</summary>
public sealed class MacAlert : Window
{
    public const double BodyWidth = 420;
    const double Pad = 32;
    int _result = -1;
    readonly MacCheckBox? _suppress;
    public bool Suppressed => _suppress?.IsChecked == true;
    public FrameworkElement Body { get; }

    public int Result => _result;

    /// <summary>Closes the alert as if button <paramref name="result"/> was clicked.</summary>
    public void Finish(int result)
    {
        _result = result;
        Close();
    }

    public MacAlert(string message, string info, IReadOnlyList<string> buttons, bool showsSuppression, string suppressionTitle = "Don't ask again", FrameworkElement? extra = null)
    {
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ShowInTaskbar = true;
        Topmost = true;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.WidthAndHeight;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        Title = message;
        Icon = Theme.Image("32");
        UseLayoutRounding = true;
        TextOptions.SetTextFormattingMode(this, TextFormattingMode.Ideal);
        TextOptions.SetTextRenderingMode(this, TextRenderingMode.ClearType);
        bool dark = Theme.IsDark;

        var content = new StackPanel { Margin = new Thickness(24, 22, 24, 24) };
        var header = new StackPanel { Orientation = Orientation.Horizontal };
        var icon = new Image { Source = Theme.Image("128"), Width = 28, Height = 28, Margin = new Thickness(0, 0, 12, 0), VerticalAlignment = VerticalAlignment.Center };
        RenderOptions.SetBitmapScalingMode(icon, BitmapScalingMode.HighQuality);
        header.Children.Add(icon);
        var title = new TextBlock
        {
            Text = message,
            FontFamily = Theme.Font,
            FontSize = 18,
            FontWeight = FontWeights.SemiBold,
            Foreground = Theme.TextPrimary,
            TextWrapping = TextWrapping.Wrap,
            MaxWidth = BodyWidth - 48 - 40,
            VerticalAlignment = VerticalAlignment.Center,
        };
        header.Children.Add(title);
        content.Children.Add(header);
        if (!string.IsNullOrEmpty(info))
        {
            var t = Mac.Text(info, 13, Theme.TextSecondary);
            t.TextWrapping = TextWrapping.Wrap;
            t.LineHeight = 21;
            t.MaxWidth = BodyWidth - 48;
            t.Margin = new Thickness(0, 12, 0, 0);
            t.HorizontalAlignment = HorizontalAlignment.Left;
            content.Children.Add(t);
        }
        if (extra != null)
        {
            extra.Margin = new Thickness(0, 16, 0, 0);
            content.Children.Add(extra);
        }
        if (showsSuppression)
        {
            _suppress = new MacCheckBox(suppressionTitle, false) { Margin = new Thickness(0, 16, 0, 0), HorizontalAlignment = HorizontalAlignment.Left };
            content.Children.Add(_suppress);
        }

        // the main action (button 0) sits rightmost
        var footer = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(24, 4, 24, 24) };
        for (int i = buttons.Count - 1; i >= 0; i--)
        {
            int idx = i;
            var b = new MacButton(buttons[i], prominent: i == 0) { Margin = new Thickness(8, 0, 0, 0) };
            b.Click += () => { _result = idx; Close(); };
            footer.Children.Add(b);
        }
        var footerHost = footer;

        var stack = new StackPanel();
        stack.Children.Add(content);
        stack.Children.Add(footerHost);

        var body = new Border
        {
            Width = BodyWidth,
            CornerRadius = new CornerRadius(Theme.CardRadius),
            Background = Theme.Surface,
            BorderBrush = (Brush?)Theme.Line ?? Theme.GlassEdge,
            BorderThickness = new Thickness(Theme.Line == null ? 0.5 : 1),
            Child = stack,
        };
        Body = body;
        var root = new Grid { Margin = new Thickness(Pad) };
        root.Children.Add(new Border
        {
            CornerRadius = new CornerRadius(Theme.CardRadius),
            Background = body.Background,
            Effect = new DropShadowEffect { BlurRadius = 30, ShadowDepth = 10, Direction = 270, Opacity = dark ? 0.5 : 0.16 },
        });
        root.Children.Add(body);
        Content = root;
        MouseLeftButtonDown += (_, e) => { if (e.ButtonState == MouseButtonState.Pressed) try { DragMove(); } catch { } };
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) { _result = buttons.Count - 1; Close(); }
            if (e.Key == Key.Enter && !(e.OriginalSource is TextBox { AcceptsReturn: true })) { _result = 0; Close(); }
        };
        Loaded += (_, _) => Native.ForceForeground(new WindowInteropHelper(this).Handle);
    }

    public static (int Result, bool Suppressed) Show(string message, string info, IReadOnlyList<string> buttons, bool showsSuppression = false)
    {
        var a = new MacAlert(message, info, buttons, showsSuppression);
        a.ShowDialog();
        return (a._result, a.Suppressed);
    }

    public static void LoginItemPrompt()
    {
        var (r, suppressed) = Show($"Launch {AppInfo.Name} on system startup?", "You can change this later in Settings.",
            new[] { "Launch on startup", "Don't launch" }, showsSuppression: true);
        AppSettings.Update(nameof(AppSettings.LaunchAtLogin), s =>
        {
            s.LaunchAtLogin = r == 0;
            s.SuppressLoginItemAlert = suppressed;
        });
        LoginItem.Apply(r == 0);
    }
}
