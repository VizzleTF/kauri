using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using Kauri.Core;

namespace Kauri.UI;

public enum SettingsPane { General, Menu, Type, Exclude, Shortcuts, Sync, Appearance, Beta, About }

/// <summary>Settings window: a sidebar of panes with a pill on the current one, cards on the grey ground.</summary>
public sealed class SettingsWindow : MacWindow
{
    public const double SidebarWidth = 232;
    public const double BodyWidth = SidebarWidth + SettingsLayout.ContentWidth + 48;
    public const double BodyHeight = 640;
    static SettingsWindow? _shared;

    static readonly (SettingsPane Pane, string Title, string Glyph)[] Panes =
    {
        (SettingsPane.General, "General", "\uE713"),
        (SettingsPane.Menu, "Menu", "\uE8FD"),
        (SettingsPane.Type, "Type", "\uE77F"),
        (SettingsPane.Exclude, "Exclude", "\uE733"),
        (SettingsPane.Shortcuts, "Shortcuts", "\uE765"),
        (SettingsPane.Sync, "Sync", "\uE895"),
        (SettingsPane.Appearance, "Appearance", "\uE790"),
        (SettingsPane.Beta, "Beta", "\uEA80"),
        (SettingsPane.About, "About", "\uE946"),
    };

    SettingsPane _pane;
    readonly Grid _layout = new();
    readonly StackPanel _nav = new() { Margin = new Thickness(12, 4, 12, 24) };
    readonly ScrollViewer _scroll = new() { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled, Focusable = false };
    readonly ContentControl _paneHost = new() { Focusable = false, HorizontalAlignment = HorizontalAlignment.Left };

    public SettingsWindow(SettingsPane pane = SettingsPane.General) : base(minimizable: false, zoomable: false)
    {
        _pane = pane;
        ShowInTaskbar = true;
        _layout.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(SidebarWidth) });
        _layout.ColumnDefinitions.Add(new ColumnDefinition());
        _layout.Children.Add(_nav);
        _scroll.Content = _paneHost;
        Grid.SetColumn(_scroll, 1);
        _layout.Children.Add(_scroll);
        _layout.Width = BodyWidth;
        _layout.Height = BodyHeight;
        BodyContent = _layout;
        SizeToContent = SizeToContent.WidthAndHeight;
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.W && Keyboard.Modifiers == ModifierKeys.Control) Close();
            if (e.Key == Key.Escape) Close();
        };
        Show(pane, initial: true);
    }

    public static void ShowShared(SettingsPane? pane = null)
    {
        if (_shared == null)
        {
            _shared = new SettingsWindow(pane ?? SettingsPane.General);
            _shared.Closed += (_, _) => _shared = null;
            _shared.WindowStartupLocation = WindowStartupLocation.CenterScreen;
            _shared.Show();
        }
        else if (pane is SettingsPane p) _shared.Show(p);
        _shared.Activate();
        Native.ForceForeground(new System.Windows.Interop.WindowInteropHelper(_shared).Handle);
    }

    protected override void ApplyTheme()
    {
        base.ApplyTheme();
        Rebuild();
    }

    void Rebuild()
    {
        BuildNav();
        _paneHost.Content = BuildPane(_pane);
        _scroll.ScrollToTop();
    }

    public void Show(SettingsPane pane, bool initial = false)
    {
        _pane = pane;
        MacTitle = AppInfo.DisplayName + " Settings";
        Rebuild();
    }

    bool Dark => IsDarkAppearance;

    /// <summary>For renders: takes the body out of the window, grown to the whole pane, on the window's ground.</summary>
    public FrameworkElement DevDetachFullHeight()
    {
        BodyContent = null;
        _layout.Height = double.NaN;
        _layout.MinHeight = BodyHeight;
        _scroll.VerticalScrollBarVisibility = ScrollBarVisibility.Disabled;
        var root = new Grid { Background = Theme.Bg, Width = BodyWidth };
        root.Children.Add(new Border { Background = Theme.Glow, Height = 0.7 * BodyHeight, VerticalAlignment = VerticalAlignment.Top });
        root.Children.Add(_layout);
        return root;
    }

    static string PaneTitle(SettingsPane pane) => Panes.First(p => p.Pane == pane).Title;

    void BuildNav()
    {
        _nav.Children.Clear();
        _nav.Children.Add(new TextBlock
        {
            Text = "Settings",
            FontFamily = Theme.Font,
            FontSize = 26,
            FontWeight = FontWeights.Bold,
            Foreground = Theme.TextPrimary,
            Margin = new Thickness(12, 16, 0, 14),
        });
        foreach (var (pane, title, glyph) in Panes)
        {
            bool on = pane == _pane;
            var row = new Border
            {
                Height = 38,
                Margin = new Thickness(0, 0, 0, 1),
                CornerRadius = new CornerRadius(Theme.SmallRadius),
                Background = on ? Theme.Pill : Brushes.Transparent,
                Cursor = Cursors.Hand,
            };
            var sp = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(12, 0, 12, 0), VerticalAlignment = VerticalAlignment.Center };
            sp.Children.Add(Mac.Icon(glyph, 16, on ? Theme.PillFg : Theme.TextSecondary));
            var label = Mac.Text(title, 13, on ? Theme.PillFg : Theme.TextPrimary, on ? FontWeights.SemiBold : FontWeights.Normal);
            label.Margin = new Thickness(12, 0, 0, 1);
            label.VerticalAlignment = VerticalAlignment.Center;
            sp.Children.Add(label);
            row.Child = sp;
            row.MouseEnter += (_, _) => { if (!on) row.Background = Theme.Hover; };
            row.MouseLeave += (_, _) => { if (!on) row.Background = Brushes.Transparent; };
            row.MouseLeftButtonUp += (_, e) => { e.Handled = true; Show(pane); };
            row.MouseLeftButtonDown += (_, e) => e.Handled = true;
            _nav.Children.Add(row);
        }
    }

    // ---------------- Panes ----------------

    static AppSettings S => AppSettings.Shared;

    static void Set(string name, Action<AppSettings> a) => AppSettings.Update(name, a);

    static SettingRow Toggle(string title, bool value, string name, Action<AppSettings, bool> set, string? sub = null) =>
        SettingsLayout.Toggle(title, sub, value, v => Set(name, s => set(s, v)));

    static SettingRow Row(string title, FrameworkElement control, string? sub = null) => SettingsLayout.Row(title, sub, control);

    static Border Card(string? title, string? note, params FrameworkElement[] rows) => SettingsLayout.Card(title, note, rows);

    MacNumberField Number(int value, int min, int max, string name, Action<AppSettings, int> set, string? unit = "items", string? caption = null)
    {
        var f = new MacNumberField(value, min, max, unit, caption);
        f.ValueChanged += v => Set(name, s => set(s, v));
        return f;
    }

    /// <summary>A switch that enables the rows that depend on it.</summary>
    static void Enables(SettingRow master, params UIElement[] dependents)
    {
        foreach (var d in dependents) d.IsEnabled = master.Switch!.IsOn;
        master.Switch!.Changed += v => { foreach (var d in dependents) d.IsEnabled = v; };
    }

    FrameworkElement BuildPane(SettingsPane pane)
    {
        var el = BuildPaneContent(pane);
        // Like AppKit, the first text field becomes first responder when the pane appears.
        el.Loaded += (_, _) =>
        {
            var first = FindFirst<MacNumberField>(el);
            if (first == null) return;
            if (KeyWindowState.ForceActive != null) first.DevShowFocus();
            else Dispatcher.BeginInvoke(first.FocusField, System.Windows.Threading.DispatcherPriority.Input);
        };
        return el;
    }

    static T? FindFirst<T>(DependencyObject root) where T : DependencyObject
    {
        for (int i = 0; i < VisualTreeHelper.GetChildrenCount(root); i++)
        {
            var c = VisualTreeHelper.GetChild(root, i);
            if (c is T t) return t;
            var r = FindFirst<T>(c);
            if (r != null) return r;
        }
        return null;
    }

    FrameworkElement BuildPaneContent(SettingsPane pane) => pane switch
    {
        SettingsPane.General => General(),
        SettingsPane.Menu => MenuPane(),
        SettingsPane.Type => TypePane(),
        SettingsPane.Exclude => ExcludePane(),
        SettingsPane.Shortcuts => ShortcutsPane(),
        SettingsPane.Sync => SettingsLayout.Page("Sync", "Snippets, folders and, if you want, text history on all your PCs and Macs, encrypted on this PC first.", new SyncPane(Dark)),
        SettingsPane.Appearance => AppearancePane(),
        SettingsPane.Beta => BetaPane(),
        _ => AboutPane(),
    };

    FrameworkElement General()
    {
        var periodic = new MacPopUp(Enum.GetValues<HistoryClearInterval>().Select(v => new PopUpOption(v, IntervalTitle(v))).ToList(), S.HistoryClearInterval);
        periodic.SelectionChanged += v => Set(nameof(S.HistoryClearInterval), s => s.HistoryClearInterval = (HistoryClearInterval)v);
        var periodicRow = Row("Interval", periodic);
        var periodicToggle = Toggle("Clear history periodically", S.ClearsHistoryPeriodically, nameof(S.ClearsHistoryPeriodically), (s, v) => s.ClearsHistoryPeriodically = v);
        Enables(periodicToggle, periodicRow);

        var sort = new MacPopUp(new[] { new PopUpOption(false, "Date Created"), new PopUpOption(true, "Last Used") }, S.ReordersClipsAfterPasting);
        sort.SelectionChanged += v => Set(nameof(S.ReordersClipsAfterPasting), s => s.ReordersClipsAfterPasting = (bool)v);

        var iconSize = new Size(18, 18);
        var icon = new MacPopUp(new[]
        {
            new PopUpOption(1, "Standard", Theme.Image("tray"), iconSize),
            new PopUpOption(2, "Reversed", Theme.Image("tray_reversed"), iconSize),
            new PopUpOption(0, "Hidden"),
        }, S.StatusItemDisplayMode);
        icon.SelectionChanged += v => Set(nameof(S.StatusItemDisplayMode), s => s.StatusItemDisplayMode = (int)v);

        var login = Toggle("Launch on login", S.LaunchAtLogin, nameof(S.LaunchAtLogin), (s, v) => s.LaunchAtLogin = v);
        login.Switch!.Changed += LoginItem.Apply;

        return SettingsLayout.Page("General", null,
            Card("Behavior", null,
                login,
                Toggle("Paste automatically after selection", S.PastesAutomatically, nameof(S.PastesAutomatically), (s, v) => s.PastesAutomatically = v),
                Row("Tray icon", icon)),
            Card("History", null,
                Row("History limit", Number(S.MaximumHistoryCount, 1, 1000, nameof(S.MaximumHistoryCount), (s, v) => s.MaximumHistoryCount = v)),
                Row("Sort history by", sort)),
            Card("Automatic deletion", $"Clears all history at the selected interval while {AppInfo.Name} is running. Snippets are not deleted.",
                Toggle($"Clear history when {AppInfo.Name} quits", S.ClearsHistoryOnQuit, nameof(S.ClearsHistoryOnQuit), (s, v) => s.ClearsHistoryOnQuit = v),
                periodicToggle,
                periodicRow));
    }

    static string IntervalTitle(HistoryClearInterval v) => v switch
    {
        HistoryClearInterval.FiveMinutes => "Every 5 minutes",
        HistoryClearInterval.ThirtyMinutes => "Every 30 minutes",
        HistoryClearInterval.OneHour => "Every hour",
        HistoryClearInterval.FourHours => "Every 4 hours",
        HistoryClearInterval.EightHours => "Every 8 hours",
        HistoryClearInterval.OneDay => "Every day",
        HistoryClearInterval.ThreeDays => "Every 3 days",
        _ => "Every 7 days",
    };

    FrameworkElement MenuPane()
    {
        var replace = Toggle("Replace the previous entry", S.OverwritesDuplicateHistory, nameof(S.OverwritesDuplicateHistory), (s, v) => s.OverwritesDuplicateHistory = v);
        var dup = Toggle("Save duplicate clipboard content", S.AllowsDuplicateHistory, nameof(S.AllowsDuplicateHistory), (s, v) => s.AllowsDuplicateHistory = v);
        Enables(dup, replace);

        var zero = Toggle("Start numbering at 0", S.StartsMenuItemTitlesAtZero, nameof(S.StartsMenuItemTitlesAtZero), (s, v) => s.StartsMenuItemTitlesAtZero = v);
        var numbers = Toggle("Mark menu items with numbers", S.MarksMenuItemsWithNumbers, nameof(S.MarksMenuItemsWithNumbers), (s, v) => s.MarksMenuItemsWithNumbers = v);
        Enables(numbers, zero);

        var warn = Toggle("Show a warning before clearing history", S.ShowsClearHistoryAlert, nameof(S.ShowsClearHistoryAlert), (s, v) => s.ShowsClearHistoryAlert = v);
        var clear = Toggle("Add a menu item to clear history", S.ShowsClearHistoryMenuItem, nameof(S.ShowsClearHistoryMenuItem), (s, v) => s.ShowsClearHistoryMenuItem = v);
        Enables(clear, warn);

        var tipLength = Row("Maximum tooltip length", Number(S.MaximumToolTipLength, 1, 10000, nameof(S.MaximumToolTipLength), (s, v) => s.MaximumToolTipLength = v, "characters"));
        var tips = Toggle("Show tooltips on menu items", S.ShowsToolTipsOnMenuItems, nameof(S.ShowsToolTipsOnMenuItems), (s, v) => s.ShowsToolTipsOnMenuItems = v);
        Enables(tips, tipLength);

        var sizeRow = new StackPanel { Orientation = Orientation.Horizontal };
        sizeRow.Children.Add(Number(S.ThumbnailWidth, 1, 512, nameof(S.ThumbnailWidth), (s, v) => s.ThumbnailWidth = v, null, "Width"));
        var hField = Number(S.ThumbnailHeight, 1, 512, nameof(S.ThumbnailHeight), (s, v) => s.ThumbnailHeight = v, "px", "Height");
        hField.Margin = new Thickness(8, 0, 0, 0);
        sizeRow.Children.Add(hField);
        var size = Row("Image size", sizeRow);
        var images = Toggle("Show images", S.ShowsImagesInMenu, nameof(S.ShowsImagesInMenu), (s, v) => s.ShowsImagesInMenu = v);
        Enables(images, size);

        return SettingsLayout.Page("Menu", null,
            Card("Layout", "Additional history is grouped into folders. Set the top level to 0 to group all history into folders.",
                Row("History items at the top level", Number(S.InlineMenuItemLimit, 0, 100, nameof(S.InlineMenuItemLimit), (s, v) => s.InlineMenuItemLimit = v)),
                Row("Items per folder", Number(S.FolderMenuItemLimit, 1, 100, nameof(S.FolderMenuItemLimit), (s, v) => s.FolderMenuItemLimit = v)),
                Row("Maximum text length", Number(S.MaximumMenuItemTitleLength, 1, 1000, nameof(S.MaximumMenuItemTitleLength), (s, v) => s.MaximumMenuItemTitleLength = v, "characters"))),
            Card("Clipboard history", null, dup, replace),
            Card("Menu items", null,
                Toggle("Show icons in menu items", S.ShowsIconsInMenu, nameof(S.ShowsIconsInMenu), (s, v) => s.ShowsIconsInMenu = v),
                numbers,
                zero,
                Toggle("Use number keys as shortcuts", S.AddsNumericKeyEquivalents, nameof(S.AddsNumericKeyEquivalents), (s, v) => s.AddsNumericKeyEquivalents = v),
                Toggle("Show snippets above history", S.ShowsSnippetsAboveHistory, nameof(S.ShowsSnippetsAboveHistory), (s, v) => s.ShowsSnippetsAboveHistory = v)),
            Card("Clear history", null, clear, warn),
            Card("Tooltips", null, tips, tipLength),
            Card("Previews", null,
                images,
                size,
                Toggle("Show color code preview", S.ShowsColorPreviewInMenu, nameof(S.ShowsColorPreviewInMenu), (s, v) => s.ShowsColorPreviewInMenu = v)));
    }

    FrameworkElement TypePane()
    {
        SettingRow T(string title, string key) => Toggle(title, S.IsTypeEnabled(key), nameof(S.PasteboardTypes), (s, v) => s.PasteboardTypes[key] = v);
        return SettingsLayout.Page("Type", null,
            Card("Save to history", null,
                T("Plain Text", ClipTypes.String),
                T("Rich Text Format (RTF)", ClipTypes.Rtf),
                T("PDF", ClipTypes.Pdf),
                T("Files", ClipTypes.Filenames),
                T("URL", ClipTypes.Url),
                T("Images", ClipTypes.Image),
                T("HTML", ClipTypes.Html)),
            Card("Privacy", null,
                Toggle("Skip content marked as confidential", S.IgnoresConcealedPasteboardTypes, nameof(S.IgnoresConcealedPasteboardTypes), (s, v) => s.IgnoresConcealedPasteboardTypes = v,
                    "Password managers and some other apps mark sensitive content as confidential.")));
    }

    FrameworkElement ExcludePane() => SettingsLayout.Page("Exclude", $"{AppInfo.Name} does not save what you copy in these apps.", new ExcludedAppsView(Dark));

    FrameworkElement ShortcutsPane()
    {
        MacShortcutRecorder R(KeyCombo? combo, HotKeyAction action, bool canClear = true)
        {
            var r = new MacShortcutRecorder(combo, canClear, width: 240);
            r.Changed += c => HotKeyService.Shared.Change(action, c);
            return r;
        }
        return SettingsLayout.Page("Shortcuts", null,
            Card("Menus", null,
                Row("Main menu", R(S.MainKeyCombo, HotKeyAction.Main)),
                Row("History", R(S.HistoryKeyCombo, HotKeyAction.History)),
                Row("Snippets", R(S.SnippetKeyCombo, HotKeyAction.Snippet))),
            Card("Actions", "To keep Settings reachable even if you cannot open the menu, its shortcut can be changed but not removed.",
                Row("Clear history", R(S.ClearHistoryKeyCombo, HotKeyAction.ClearHistory)),
                Row("Edit snippets", R(S.EditSnippetsKeyCombo, HotKeyAction.EditSnippets)),
                Row("Open Settings", R(S.SettingsKeyCombo, HotKeyAction.Settings, canClear: false))));
    }

    FrameworkElement AppearancePane()
    {
        var look = new MacSegmented(new[] { ("Ledger Glass", (object)AppLook.Ledger), ("Onyx", AppLook.Onyx) }, S.Look);
        look.SelectionChanged += v => Set(nameof(S.Look), s => s.Look = (AppLook)v);
        return SettingsLayout.Page("Appearance", "Light and dark follow Windows.",
            Card("Theme", "Ledger Glass: flat cards on a grey ground. Onyx: black and white with a warm light at the top and a hairline edge on every surface.",
                Row("Look", look)));
    }

    FrameworkElement BetaPane()
    {
        SettingRow Modifier(string title, bool on, string onName, Action<AppSettings, bool> setOn, int value, string name, Action<AppSettings, int> set, out SettingRow keyRow)
        {
            var p = new MacPopUp(new[]
            {
                new PopUpOption(0, "Ctrl"), new PopUpOption(1, "Shift"),
                new PopUpOption(2, "Win"), new PopUpOption(3, "Alt"),
            }, value);
            p.SelectionChanged += v => Set(name, s => set(s, (int)v));
            keyRow = Row("Key", p);
            var t = Toggle(title, on, onName, setOn);
            Enables(t, keyRow);
            return t;
        }
        var c1 = Modifier("Paste as plain text", S.PastesPlainTextWithModifier, nameof(S.PastesPlainTextWithModifier), (s, v) => s.PastesPlainTextWithModifier = v,
            S.PlainTextPasteModifier, nameof(S.PlainTextPasteModifier), (s, v) => s.PlainTextPasteModifier = v, out var k1);
        var c2 = Modifier("Delete from history", S.DeletesHistoryWithModifier, nameof(S.DeletesHistoryWithModifier), (s, v) => s.DeletesHistoryWithModifier = v,
            S.HistoryDeletionModifier, nameof(S.HistoryDeletionModifier), (s, v) => s.HistoryDeletionModifier = v, out var k2);
        var c3 = Modifier("Paste and delete from history", S.PastesAndDeletesHistoryWithModifier, nameof(S.PastesAndDeletesHistoryWithModifier), (s, v) => s.PastesAndDeletesHistoryWithModifier = v,
            S.PasteAndDeleteHistoryModifier, nameof(S.PasteAndDeleteHistoryModifier), (s, v) => s.PasteAndDeleteHistoryModifier = v, out var k3);
        return SettingsLayout.Page("Beta", "Beta settings may not be kept after an update.",
            Card("Modifier key actions", "Hold the selected key while choosing a history item to perform the action.", c1, k1, c2, k2, c3, k3));
    }

    FrameworkElement AboutPane()
    {
        var header = new StackPanel { Orientation = Orientation.Horizontal };
        var icon = new Image { Source = Theme.Image("128"), Width = 64, Height = 64, Margin = new Thickness(0, 0, 16, 0) };
        RenderOptions.SetBitmapScalingMode(icon, BitmapScalingMode.HighQuality);
        header.Children.Add(icon);
        var names = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        names.Children.Add(Mac.Text(AppInfo.DisplayName, 17, Theme.TextPrimary, FontWeights.SemiBold));
        var ver = Mac.Text("Version " + AppInfo.Version, 12, Theme.TextSecondary);
        ver.Margin = new Thickness(0, 2, 0, 0);
        names.Children.Add(ver);
        header.Children.Add(names);

        var desc = Mac.Text("Clipboard history and snippets for Windows. Everything stays on this PC unless you turn on sync, which encrypts your snippets here before it sends them.", 13, Theme.TextPrimary);
        desc.TextWrapping = TextWrapping.Wrap;
        desc.LineHeight = 21;
        desc.Margin = new Thickness(0, 16, 0, 0);
        var credit = Mac.Text($"{AppInfo.DisplayName} is a Windows port of {AppInfo.UpstreamName} by the Clipy Project and builds on ClipMenu by Naotaka Morimoto. Both are distributed under the MIT License.", 12, Theme.TextSecondary);
        credit.TextWrapping = TextWrapping.Wrap;
        credit.LineHeight = 17;
        credit.Margin = new Thickness(0, 10, 0, 0);
        var top = new StackPanel();
        top.Children.Add(header);
        top.Children.Add(desc);
        top.Children.Add(credit);

        var buttons = new List<MacButton>();
        MacButton Add(string title, Action act, bool prominent = false)
        {
            var b = new MacButton(title, prominent);
            b.Click += act;
            buttons.Add(b);
            return b;
        }
        if (AppInfo.HomepageUrl is string home) Add("Website", () => OpenUrl(home), prominent: true);
        Add("Licenses", ShowLicenses);
        Add($"{AppInfo.UpstreamName} on GitHub", () => OpenUrl(AppInfo.UpstreamUrl));
        Add("Open data folder", () => OpenUrl(AppSettings.Directory));

        var buttonRow = SettingsLayout.Buttons(buttons.ToArray());
        buttonRow.Margin = new Thickness(0, 18, 0, 0);
        top.Children.Add(buttonRow);
        return SettingsLayout.Page("About", null, Card(null, null, SettingsLayout.Block(top, 20, 12)));
    }

    /// <summary>Show the bundled LICENSE and third-party notices in the default text editor.</summary>
    static void ShowLicenses()
    {
        try
        {
            var info = Application.GetResourceStream(new Uri("pack://application:,,,/Assets/NOTICES.txt"));
            if (info == null) return;
            var path = System.IO.Path.Combine(System.IO.Path.GetTempPath(), AppInfo.Name + "-Licenses.txt");
            using (var fs = File.Create(path)) info.Stream.CopyTo(fs);
            OpenUrl(path);
        }
        catch { }
    }

    public static void OpenUrl(string url)
    {
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); } catch { }
    }
}
