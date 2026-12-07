using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using Path = System.Windows.Shapes.Path;
using Kauri.Core;

namespace Kauri.UI;

/// <summary>Excluded apps: a card with one row per app, the selected row under a soft pill, and Add / Remove below.</summary>
public sealed class ExcludedAppsView : StackPanel
{
    readonly bool _dark;
    readonly StackPanel _rows = new();
    readonly Grid _listHost = new() { Height = 320 };
    string? _selected;
    readonly MacButton _remove;

    public ExcludedAppsView(bool dark)
    {
        _dark = dark;
        var list = SettingsLayout.Card(null, null, _listHost);
        _listHost.Children.Add(new ScrollViewer { Content = _rows, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(8) });
        list.Margin = new Thickness(0, 0, 0, 12);
        Children.Add(list);

        var add = new MacButton("Add App…", prominent: true);
        add.Click += AddApps;
        _remove = new MacButton("Remove") { Danger = true };
        _remove.Click += RemoveSelection;
        Children.Add(SettingsLayout.Buttons(add, _remove));
        Focusable = true;
        KeyDown += (_, e) => { if (e.Key is Key.Delete or Key.Back) RemoveSelection(); };
        Refresh();
    }

    void Refresh()
    {
        _rows.Children.Clear();
        while (_listHost.Children.Count > 1) _listHost.Children.RemoveAt(1);
        var apps = AppSettings.Shared.ExcludedApplications;
        foreach (var a in apps) _rows.Children.Add(Row(a));
        _remove.IsEnabled = _selected != null && apps.Any(a => a.Identifier == _selected);
        if (apps.Count == 0)
        {
            var empty = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, IsHitTestVisible = false };
            var dashed = new Rectangle
            {
                Width = 22, Height = 22, RadiusX = 5.5, RadiusY = 5.5,
                Stroke = Mac.Secondary(_dark), StrokeThickness = 1.6,
                StrokeDashArray = new DoubleCollection { 2.2, 1.9 }, StrokeDashCap = PenLineCap.Round,
                HorizontalAlignment = HorizontalAlignment.Center,
            };
            empty.Children.Add(dashed);
            var h = Mac.Text("No excluded apps", 13, Mac.Secondary(_dark), FontWeights.SemiBold);
            h.HorizontalAlignment = HorizontalAlignment.Center;
            h.Margin = new Thickness(0, 9, 0, 0);
            empty.Children.Add(h);
            var d = Mac.Text("Add an app to stop saving its clipboard history.", 11, Mac.Secondary(_dark));
            d.HorizontalAlignment = HorizontalAlignment.Center;
            d.Margin = new Thickness(0, 8, 0, 0);
            empty.Children.Add(d);
            _listHost.Children.Add(empty);
        }
    }

    FrameworkElement Row(ExcludedApplication app)
    {
        bool sel = app.Identifier == _selected;
        var row = new Border
        {
            CornerRadius = new CornerRadius(Theme.SmallRadius),
            Background = sel ? Theme.Pill : Brushes.Transparent,
            Padding = new Thickness(8, 6, 8, 6),
        };
        var sp = new StackPanel { Orientation = Orientation.Horizontal };
        var icon = new Image { Width = 28, Height = 28, Source = IconFor(app.Identifier) };
        sp.Children.Add(icon);
        var texts = new StackPanel { Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
        texts.Children.Add(Mac.Text(app.Name, 13, sel ? Theme.PillFg : Theme.TextPrimary, FontWeights.Medium));
        var id = Mac.Text(app.Identifier, 11, sel ? Theme.PillFg : Theme.TextSecondary);
        if (sel) id.Opacity = 0.75;
        id.Margin = new Thickness(0, 4, 0, 0);
        texts.Children.Add(id);
        sp.Children.Add(texts);
        row.Child = sp;
        row.MouseLeftButtonDown += (_, e) => { _selected = app.Identifier; Focus(); Refresh(); e.Handled = true; };
        return row;
    }

    static ImageSource? IconFor(string path)
    {
        try
        {
            if (!File.Exists(path)) return null;
            using var icon = System.Drawing.Icon.ExtractAssociatedIcon(path);
            if (icon == null) return null;
            return Imaging.CreateBitmapSourceFromHIcon(icon.Handle, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
        }
        catch { return null; }
    }

    void AddApps()
    {
        var dlg = new Microsoft.Win32.OpenFileDialog
        {
            Filter = "Applications (*.exe)|*.exe",
            Multiselect = true,
            InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
        };
        if (dlg.ShowDialog(Window.GetWindow(this)) != true) return;
        AppSettings.Update(nameof(AppSettings.ExcludedApplications), s =>
        {
            foreach (var f in dlg.FileNames)
            {
                if (s.ExcludedApplications.Any(a => string.Equals(a.Identifier, f, StringComparison.OrdinalIgnoreCase))) continue;
                string name;
                try { name = FileVersionInfo.GetVersionInfo(f).FileDescription is { Length: > 0 } d ? d : System.IO.Path.GetFileNameWithoutExtension(f); }
                catch { name = System.IO.Path.GetFileNameWithoutExtension(f); }
                s.ExcludedApplications.Add(new ExcludedApplication(f, name));
            }
        });
        _selected = null;
        Refresh();
    }

    void RemoveSelection()
    {
        if (_selected == null) return;
        AppSettings.Update(nameof(AppSettings.ExcludedApplications), s => s.ExcludedApplications.RemoveAll(a => a.Identifier == _selected));
        _selected = null;
        Refresh();
    }
}
