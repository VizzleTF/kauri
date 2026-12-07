using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace Kauri.UI;

/// <summary>A settings row: text on the left, its control on the right. Disabled rows fade.</summary>
public sealed class SettingRow : Grid
{
    public MacSwitch? Switch { get; init; }

    public SettingRow()
    {
        IsEnabledChanged += (_, _) => Opacity = IsEnabled ? 1 : 0.45;
    }
}

/// <summary>
/// Settings in the greekbot style (as in Tremithia): a large page title, then inset grouped
/// cards with a caps title, rows divided by a hairline that starts at the text.
/// </summary>
public static class SettingsLayout
{
    public const double ContentWidth = 600;
    const double RowPad = 20;

    /// <summary>Page: large title, an optional lead paragraph, then the cards.</summary>
    public static FrameworkElement Page(string title, string? lead, params FrameworkElement[] blocks)
    {
        var stack = new StackPanel { Width = ContentWidth, Margin = new Thickness(24, 20, 24, 28) };
        var h = new TextBlock
        {
            Text = title,
            FontFamily = Theme.Font,
            FontSize = 26,
            FontWeight = FontWeights.Bold,
            Foreground = Theme.TextPrimary,
            Margin = new Thickness(4, 0, 4, lead == null ? 18 : 6),
        };
        stack.Children.Add(h);
        if (lead != null)
        {
            var p = Mac.Text(lead, 13, Theme.TextSecondary);
            p.TextWrapping = TextWrapping.Wrap;
            p.LineHeight = 21;
            p.Margin = new Thickness(4, 0, 4, 18);
            stack.Children.Add(p);
        }
        foreach (var b in blocks) stack.Children.Add(b);
        return stack;
    }

    /// <summary>Inset card with an optional caps title and a note under the rows.</summary>
    public static Border Card(string? title, string? note, params FrameworkElement[] rows)
    {
        var stack = new StackPanel();
        if (title != null)
        {
            stack.Children.Add(new TextBlock
            {
                Text = title.ToUpperInvariant(),
                FontFamily = Theme.Font,
                FontSize = 11,
                FontWeight = FontWeights.SemiBold,
                Foreground = Theme.TextSecondary,
                Margin = new Thickness(RowPad, 16, RowPad, 4),
            });
        }
        for (int i = 0; i < rows.Length; i++)
        {
            if (i > 0) stack.Children.Add(new Border { Height = 1, Background = Theme.Sep, Margin = new Thickness(RowPad, 0, 0, 0), SnapsToDevicePixels = true });
            stack.Children.Add(rows[i]);
        }
        if (note != null)
        {
            var n = Mac.Text(note, 12, Theme.TextSecondary);
            n.TextWrapping = TextWrapping.Wrap;
            n.LineHeight = 17;
            n.Margin = new Thickness(RowPad, rows.Length == 0 ? 4 : 2, RowPad, 16);
            stack.Children.Add(n);
        }
        else if (rows.Length > 0 && title != null) stack.Children.Add(new Border { Height = 4 });
        return new Border
        {
            Child = stack,
            Background = Theme.Surface,
            CornerRadius = new CornerRadius(Theme.CardRadius),
            BorderBrush = Theme.Line,
            BorderThickness = new Thickness(Theme.Line == null ? 0 : 1),
            Margin = new Thickness(0, 0, 0, 20),
            ClipToBounds = true,
        };
    }

    /// <summary>Row: label (with an optional secondary line) on the left, control on the right.</summary>
    public static SettingRow Row(string label, string? sub, FrameworkElement? control, MacSwitch? sw = null)
    {
        var row = new SettingRow { MinHeight = sub == null ? 52 : 62, Switch = sw };
        row.ColumnDefinitions.Add(new ColumnDefinition());
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var text = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(RowPad, 10, 14, 10) };
        var l = Mac.Text(label, 13, Theme.TextPrimary);
        l.TextWrapping = TextWrapping.Wrap;
        text.Children.Add(l);
        if (sub != null)
        {
            var s = Mac.Text(sub, 12, Theme.TextSecondary);
            s.TextWrapping = TextWrapping.Wrap;
            s.Margin = new Thickness(0, 3, 0, 0);
            text.Children.Add(s);
        }
        row.Children.Add(text);
        if (control != null)
        {
            control.VerticalAlignment = VerticalAlignment.Center;
            control.Margin = new Thickness(0, 8, RowPad, 8);
            Grid.SetColumn(control, 1);
            row.Children.Add(control);
        }
        return row;
    }

    /// <summary>Row with a switch.</summary>
    public static SettingRow Toggle(string label, string? sub, bool value, Action<bool> changed)
    {
        var sw = new MacSwitch(value);
        sw.Changed += changed;
        return Row(label, sub, sw, sw);
    }

    /// <summary>Free-form content padded like a row (lists, button groups).</summary>
    public static FrameworkElement Block(FrameworkElement content, double top = 14, double bottom = 16)
    {
        content.Margin = new Thickness(RowPad, top, RowPad, bottom);
        return content;
    }

    /// <summary>Buttons in a row, wrapping when they run out of room.</summary>
    public static WrapPanel Buttons(params MacButton[] buttons)
    {
        var w = new WrapPanel();
        foreach (var b in buttons)
        {
            b.Margin = new Thickness(0, 0, 8, 8);
            w.Children.Add(b);
        }
        return w;
    }
}
