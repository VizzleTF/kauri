using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Threading;
using Kauri.Core;

namespace Kauri.UI;

public sealed class MacMenuItem
{
    public string Title { get; set; } = "";
    /// <summary>When set, the title is rendered as "&lt;n&gt;  Title" with tabular digits.</summary>
    public int? Number { get; set; }
    /// <summary>When set, the title is rendered as "a – b" with tabular digits.</summary>
    public (int First, int Last)? Range { get; set; }
    /// <summary>Segoe Fluent Icons glyph shown in the icon column.</summary>
    public string? Glyph { get; set; }
    public ImageSource? Image { get; set; }
    /// <summary>Template images are tinted with the text colour.</summary>
    public bool ImageIsTemplate { get; set; }
    public Size ImageSize { get; set; }
    public Color? Swatch { get; set; }
    /// <summary>Key that is pressed together with Ctrl (shown as "Ctrl+key").</summary>
    public string? KeyEquivalent { get; set; }
    public bool IsEnabled { get; set; } = true;
    public bool IsChecked { get; set; }
    public bool IsHeader { get; set; }
    public bool IsSeparator { get; set; }
    public List<MacMenuItem>? Submenu { get; set; }
    public Action? Action { get; set; }
    public string? ToolTip { get; set; }
    /// <summary>Full text the menu search matches against; items without it are not searched.</summary>
    public string? SearchText { get; set; }

    public bool IsSelectable => !IsSeparator && !IsHeader && IsEnabled;
    public string PlainTitle => Range is { } r ? $"{r.First} - {r.Last}" : Number is int n ? $"{n}. {Title}" : Title;

    public static MacMenuItem Separator() => new() { IsSeparator = true, IsEnabled = false };
    public static MacMenuItem Header(string title) => new() { Title = title, IsHeader = true, IsEnabled = false };
}

/// <summary>Renders menu items as the design system's popover menu, keeping Clipy's menu structure.</summary>
public sealed class MacMenuView : Border
{
    public const double Padding = 6;
    public const double RowHeight = 32;
    public const double HeaderHeight = 28;
    public const double SeparatorHeight = 9;
    public const double CornerRadiusValue = Theme.InRadius;
    const double TextInset = 12;
    const double IconColumn = 28;
    const double Trailing = 12;
    const double ColumnGap = 28;
    const double HighlightInset = 6;
    const double HighlightRadius = Theme.SmallRadius;

    public IReadOnlyList<MacMenuItem> Items { get; }
    readonly List<FrameworkElement> _rows = new();
    readonly List<Border> _highlights = new();
    readonly StackPanel _stack = new();
    public ScrollViewer Scroller { get; } = new()
    {
        VerticalScrollBarVisibility = ScrollBarVisibility.Hidden,
        HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
        Focusable = false,
    };
    int _selected = -1;
    bool _hasIconColumn, _hasStateColumn;
    public double MenuWidth { get; private set; }
    public double ContentHeight { get; private set; }

    public event Action<int>? RowHovered;
    public event Action<int>? RowClicked;

    public int SelectedIndex => _selected;

    public MacMenuView(IReadOnlyList<MacMenuItem> items, bool isSubmenu = false, double minWidth = 0)
    {
        Items = items;
        CornerRadius = new CornerRadius(CornerRadiusValue);
        Background = Theme.Menu.Background;
        BorderBrush = Theme.Menu.Border;
        BorderThickness = new Thickness(0.5);
        UseLayoutRounding = true;
        SnapsToDevicePixels = true;
        TextOptions.SetTextFormattingMode(this, TextFormattingMode.Ideal);
        TextOptions.SetTextRenderingMode(this, TextRenderingMode.ClearType);
        Child = Scroller;
        Scroller.Content = _stack;
        _stack.Margin = new Thickness(0, Padding - 1, 0, Padding - 1);
        Build(minWidth);
    }

    static TextBlock MakeText(string text, Brush fg, double size = 14, FontWeight? weight = null) => new()
    {
        Text = text,
        FontFamily = Theme.Font,
        FontSize = size,
        FontWeight = weight ?? FontWeights.Normal,
        Foreground = fg,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.None,
        Margin = new Thickness(0, 0, 0, 1),
    };

    static void AddTabularNumber(InlineCollection inlines, int n)
    {
        var run = new Run(n.ToString(CultureInfo.InvariantCulture));
        Typography.SetNumeralAlignment(run, FontNumeralAlignment.Tabular);
        inlines.Add(run);
    }

    int _digits = 1;

    TextBlock TitleBlock(MacMenuItem item, Brush fg)
    {
        if (item.IsHeader) return MakeText(item.Title, Theme.Menu.Secondary, 12, FontWeights.SemiBold);
        var t = MakeText("", fg);
        t.Text = null;
        if (item.Range is { } r)
        {
            AddTabularNumber(t.Inlines, r.First);
            t.Inlines.Add(new Run(" – "));
            AddTabularNumber(t.Inlines, r.Last);
        }
        else if (item.Number is int n)
        {
            // Right-align numbers in a fixed column using figure spaces (same width as tabular digits).
            var digits = n.ToString(CultureInfo.InvariantCulture);
            var num = new Run(new string(' ', Math.Max(0, _digits - digits.Length)) + digits) { Foreground = Theme.Menu.Secondary };
            Typography.SetNumeralAlignment(num, FontNumeralAlignment.Tabular);
            t.Inlines.Add(num);
            t.Inlines.Add(new Run("   " + item.Title));
        }
        else
        {
            t.Inlines.Add(new Run(item.Title));
        }
        return t;
    }

    static double Measure(FrameworkElement e)
    {
        e.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        return e.DesiredSize.Width;
    }

    static double IconWidth(MacMenuItem item) =>
        item.Glyph != null ? 16 : (item.Image != null || item.Swatch != null) ? item.ImageSize.Width : 0;

    double ItemTextStart(MacMenuItem item)
    {
        double x = TextInset + (_hasStateColumn ? 24 : 0);
        double iw = IconWidth(item);
        if (iw > 20) return x + iw + 12;
        if (_hasIconColumn && !item.IsHeader) return x + IconColumn;
        return x;
    }

    static double ItemRowHeight(MacMenuItem item)
    {
        if (item.IsSeparator) return SeparatorHeight;
        if (item.IsHeader) return HeaderHeight;
        if ((item.Image != null || item.Swatch != null) && item.ImageSize.Height > 20) return Math.Max(RowHeight, item.ImageSize.Height + 8);
        return RowHeight;
    }

    void Build(double minWidth)
    {
        _hasStateColumn = Items.Any(i => i.IsChecked);
        _digits = Items.Where(i => i.Number != null).Select(i => i.Number!.Value.ToString(CultureInfo.InvariantCulture).Length).DefaultIfEmpty(1).Max();
        _hasIconColumn = Items.Any(i => !i.IsHeader && IconWidth(i) is > 0 and <= 20);
        double maxTitleEnd = 0, rightCol = 0;
        foreach (var item in Items)
        {
            if (item.IsSeparator) continue;
            maxTitleEnd = Math.Max(maxTitleEnd, ItemTextStart(item) + Measure(TitleBlock(item, Theme.Menu.Text)));
            if (item.KeyEquivalent != null)
                rightCol = Math.Max(rightCol, Measure(ShortcutText(item.KeyEquivalent, Theme.Menu.Secondary)));
            if (item.Submenu != null)
                rightCol = Math.Max(rightCol, 12);
        }
        MenuWidth = Math.Ceiling(maxTitleEnd + (rightCol > 0 ? ColumnGap + rightCol : 0) + Trailing + 4);
        MenuWidth = Math.Max(MenuWidth, Math.Max(minWidth, 120));
        Width = MenuWidth;

        double h = 0;
        for (int i = 0; i < Items.Count; i++)
        {
            var row = BuildRow(i);
            _rows.Add(row);
            _stack.Children.Add(row);
            h += row.Height;
        }
        ContentHeight = h + Padding * 2;
    }

    static TextBlock ShortcutText(string key, Brush fg) => MakeText("Ctrl+" + key, fg, 12);

    FrameworkElement BuildRow(int index)
    {
        var item = Items[index];
        var grid = new Grid { Height = ItemRowHeight(item), Background = Brushes.Transparent, Tag = index };
        if (item.IsSeparator)
        {
            grid.Children.Add(new Border { Height = 1, VerticalAlignment = VerticalAlignment.Center, Background = Theme.Menu.Separator });
            _highlights.Add(new Border());
            return grid;
        }

        var hl = new Border
        {
            CornerRadius = new CornerRadius(HighlightRadius),
            Margin = new Thickness(HighlightInset, 1, HighlightInset, 1),
            Background = Brushes.Transparent,
        };
        _highlights.Add(hl);
        grid.Children.Add(hl);
        Populate(grid, item);

        if (!string.IsNullOrEmpty(item.ToolTip))
        {
            grid.ToolTip = new MacToolTip(item.ToolTip);
            ToolTipService.SetInitialShowDelay(grid, 800);
            ToolTipService.SetShowDuration(grid, 60000);
            ToolTipService.SetPlacement(grid, System.Windows.Controls.Primitives.PlacementMode.Mouse);
        }

        grid.MouseEnter += (_, _) => RowHovered?.Invoke(index);
        grid.MouseLeftButtonUp += (_, e) => { RowClicked?.Invoke(index); e.Handled = true; };
        return grid;
    }

    void Populate(Grid grid, MacMenuItem item)
    {
        Brush fg = item.IsEnabled || item.IsHeader ? Theme.Menu.Text : Theme.Menu.Disabled;
        double left = TextInset + (_hasStateColumn ? 24 : 0);

        if (item.IsChecked)
        {
            var check = Mac.Icon("\uE73E", 12, fg);
            check.HorizontalAlignment = HorizontalAlignment.Left;
            check.Margin = new Thickness(TextInset + 2, 0, 0, 0);
            grid.Children.Add(check);
        }

        if (item.Glyph != null)
        {
            var g = Mac.Icon(item.Glyph, 16, fg);
            g.HorizontalAlignment = HorizontalAlignment.Left;
            g.Margin = new Thickness(left, 0, 0, 0);
            grid.Children.Add(g);
        }
        else if (item.Image != null || item.Swatch != null)
        {
            FrameworkElement img;
            if (item.Swatch is Color c)
            {
                img = new Border { Background = new SolidColorBrush(c), Width = item.ImageSize.Width, Height = item.ImageSize.Height, CornerRadius = new CornerRadius(3), BorderBrush = Theme.Menu.Separator, BorderThickness = new Thickness(1) };
            }
            else if (item.ImageIsTemplate)
            {
                img = new Border
                {
                    Width = item.ImageSize.Width,
                    Height = item.ImageSize.Height,
                    Background = fg,
                    OpacityMask = new ImageBrush(item.Image) { Stretch = Stretch.Fill },
                };
            }
            else
            {
                img = new Image { Source = item.Image, Width = item.ImageSize.Width, Height = item.ImageSize.Height, Stretch = Stretch.Fill };
                RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.HighQuality);
            }
            img.HorizontalAlignment = HorizontalAlignment.Left;
            img.VerticalAlignment = VerticalAlignment.Center;
            img.Margin = new Thickness(left, 0, 0, 0);
            grid.Children.Add(img);
        }

        var title = TitleBlock(item, fg);
        title.HorizontalAlignment = HorizontalAlignment.Left;
        title.Margin = new Thickness(ItemTextStart(item), item.IsHeader ? 4 : 0, 0, 1);
        grid.Children.Add(title);

        if (item.KeyEquivalent != null)
        {
            var ke = ShortcutText(item.KeyEquivalent, Theme.Menu.Secondary);
            ke.HorizontalAlignment = HorizontalAlignment.Right;
            ke.Margin = new Thickness(0, 0, Trailing + 4, 1);
            grid.Children.Add(ke);
        }
        if (item.Submenu != null)
        {
            var chevron = Mac.Icon("\uE76C", 12, Theme.Menu.Secondary);
            chevron.HorizontalAlignment = HorizontalAlignment.Right;
            chevron.Margin = new Thickness(0, 0, Trailing + 2, 0);
            grid.Children.Add(chevron);
        }
    }

    public void SetSelected(int index, bool openSubmenuGrey = false)
    {
        if (_selected == index) return;
        var prev = _selected;
        _selected = index;
        if (prev >= 0 && prev < _rows.Count) Apply(prev);
        if (index >= 0) { Apply(index); _rows[index].BringIntoView(); }
    }

    void Apply(int i)
    {
        if (Items[i].IsSeparator) return;
        _highlights[i].Background = i == _selected ? Theme.Menu.Hover : Brushes.Transparent;
    }

    public double RowTop(int index)
    {
        double y = Padding;
        for (int i = 0; i < index; i++) y += _rows[i].Height;
        return y - Scroller.VerticalOffset;
    }
}

/// <summary>Windows 11 style tooltip.</summary>
public sealed class MacToolTip : ToolTip
{
    public MacToolTip(string text)
    {
        OverridesDefaultStyle = true;
        HasDropShadow = false;
        Background = Brushes.Transparent;
        BorderThickness = new Thickness(0);
        var t = new TextBlock
        {
            Text = text,
            FontFamily = Theme.Font,
            FontSize = 12,
            Foreground = Theme.TextPrimary,
            TextWrapping = TextWrapping.Wrap,
            MaxWidth = 320,
        };
        var b = new Border
        {
            Child = t,
            Padding = new Thickness(9, 6, 9, 8),
            CornerRadius = new CornerRadius(Theme.SmallRadius),
            Background = Theme.Surface,
            BorderBrush = Theme.GlassEdge,
            BorderThickness = new Thickness(1),
            Margin = new Thickness(0, 0, 8, 8),
            Effect = new DropShadowEffect { BlurRadius = 8, ShadowDepth = 2, Direction = 270, Opacity = 0.18 },
        };
        Template = new ControlTemplate(typeof(ToolTip)) { VisualTree = new FrameworkElementFactory(typeof(ContentPresenter)) };
        Content = b;
    }
}

/// <summary>Popup window hosting a <see cref="MacMenuView"/>; behaves like NSMenu tracking.</summary>
public sealed class MacMenuWindow : Window
{
    public const double ShadowPad = 25;
    public MacMenuView View { get; private set; }
    readonly MacMenuWindow? _parent;
    MacMenuWindow? _child;
    int _childIndex = -1;
    bool _closing;
    IReadOnlyList<MacMenuItem> _allItems = Array.Empty<MacMenuItem>();
    string _query = "";
    const int MaxSearchResults = 50;
    readonly DispatcherTimer _submenuTimer = new() { Interval = TimeSpan.FromMilliseconds(120) };
    int _pendingSubmenu = -1;
    Point _lastMouse;

    public event Action? MenuClosed;

    readonly Window? _popUpOwner;

    public MacMenuWindow(IReadOnlyList<MacMenuItem> items, MacMenuWindow? parent = null, Window? popUpOwner = null, double minWidth = 0)
    {
        _parent = parent;
        _popUpOwner = popUpOwner;
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ShowInTaskbar = false;
        Topmost = true;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.WidthAndHeight;
        ShowActivated = false;

        _allItems = items;
        View = new MacMenuView(items, isSubmenu: parent != null, minWidth: minWidth);
        Content = BuildHost(View);

        View.RowHovered += OnRowHovered;
        View.RowClicked += OnRowClicked;
        _submenuTimer.Tick += (_, _) =>
        {
            _submenuTimer.Stop();
            if (_pendingSubmenu >= 0 && _pendingSubmenu == View.SelectedIndex) OpenSubmenu(_pendingSubmenu, false);
        };
        MouseWheel += (_, e) => View.Scroller.ScrollToVerticalOffset(View.Scroller.VerticalOffset - e.Delta / 3.0);
        SourceInitialized += (_, _) =>
        {
            var hwnd = new WindowInteropHelper(this).Handle;
            int ex = Native.GetWindowLongW(hwnd, -20);
            ex |= 0x80; // WS_EX_TOOLWINDOW
            if (!_activates) ex |= 0x08000000; // WS_EX_NOACTIVATE
            Native.SetWindowLongW(hwnd, -20, ex);
        };
        if (parent == null)
        {
            Closed += (_, _) => Trace?.Invoke($"closed after {(DateTime.UtcNow - _shownAt).TotalMilliseconds:F0} ms");
            // Keys arrive here only when the menu holds the activation (over an elevated app).
            PreviewKeyDown += (_, e) =>
            {
                if (OnKey(e.Key == Key.System ? e.SystemKey : e.Key, Keyboard.Modifiers.HasFlag(ModifierKeys.Control))) e.Handled = true;
            };
            TextInput += (_, e) =>
            {
                if (!string.IsNullOrEmpty(e.Text) && !Keyboard.Modifiers.HasFlag(ModifierKeys.Control)) OnText(e.Text);
            };
            Deactivated += (_, _) => { if (_activates) CloseAll(); };
        }
        MouseMove += (_, e) => _lastMouse = e.GetPosition(this);
    }

    /// <summary>Menu body plus the soft shadow, inside a <see cref="ShadowPad"/> margin.</summary>
    public static Grid BuildHost(MacMenuView view)
    {
        var host = new Grid { Margin = new Thickness(ShadowPad) };
        host.Children.Add(new Border
        {
            CornerRadius = new CornerRadius(MacMenuView.CornerRadiusValue),
            Background = Theme.Menu.Background,
            Effect = new DropShadowEffect { BlurRadius = 30, ShadowDepth = 10, Direction = 270, Opacity = Theme.IsDark ? 0.5 : 0.16, Color = Colors.Black },
        });
        host.Children.Add(view);
        return host;
    }

    MacMenuWindow Root => _parent?.Root ?? this;

    MacMenuWindow Deepest
    {
        get
        {
            var m = this;
            while (m._child != null && m._child.View.SelectedIndex >= 0) m = m._child;
            return m;
        }
    }

    /// <summary>
    /// Show with the menu body's top-left at <paramref name="point"/> (screen pixels), inside the work area
    /// of that monitor. A menu that does not fit below opens upward with its bottom at
    /// <paramref name="flipAbove"/>, the top of the caret line; without one it moves up just enough.
    /// </summary>
    internal void ShowAt(Native.POINT point, bool anchorBottom = false, bool highlightFirst = false, int selectIndex = -1, int? flipAbove = null)
    {
        // WPF places windows in DIPs of whichever monitor they land on, so the menu appears
        // transparent and is moved in pixels once its window exists
        var (_, scale) = Native.MonitorAt(point);
        Left = point.X / scale;
        Top = point.Y / scale;
        Opacity = 0;
        if (_parent == null)
        {
            // Normally the menu never takes the activation: the app in front keeps the foreground
            // and focus, so Windows' foreground lock has nothing to refuse. Input bound for an
            // elevated app never reaches this process's hooks, so over one the menu activates.
            _shownAt = DateTime.UtcNow;
            var front = Native.GetForegroundWindow();
            _activates = Native.IsAboveThisProcess(front);
            ShowActivated = _activates;
            Trace?.Invoke($"show menu over {Native.Describe(front)}{(_activates ? ", elevated: taking the activation" : "")}");
            Show();
            if (_activates)
            {
                Native.ForceForeground(new WindowInteropHelper(this).Handle);
                Activate();
            }
            StartInputHooks();
        }
        else Show();
        Place(point, anchorBottom, flipAbove);
        Opacity = 1;
        if (highlightFirst) SelectFirst();
        else if (selectIndex >= 0) View.SetSelected(selectIndex);
    }

    void Place(Native.POINT point, bool anchorBottom, int? flipAbove)
    {
        var (wa, scale) = Native.MonitorAt(point);
        double maxHeight = (wa.Bottom - wa.Top) / scale;
        View.Height = View.ContentHeight > maxHeight ? maxHeight : double.NaN;
        int w = (int)Math.Ceiling(View.MenuWidth * scale);
        int h = (int)Math.Ceiling(Math.Min(View.ContentHeight, maxHeight) * scale);
        int x = point.X, y = anchorBottom ? point.Y - h : point.Y;
        if (y + h > wa.Bottom && flipAbove is int above && above - h >= wa.Top) y = above - h;
        x = Math.Max(wa.Left, Math.Min(x, wa.Right - w));
        y = Math.Max(wa.Top, Math.Min(y, wa.Bottom - h));
        int pad = (int)Math.Round(ShadowPad * scale);
        var hwnd = new WindowInteropHelper(this).Handle;
        // twice: the first move can cross onto a monitor with another DPI, which rescales the window and shifts it
        for (int i = 0; i < 2; i++)
            Native.SetWindowPos(hwnd, IntPtr.Zero, x - pad, y - pad, 0, 0, Native.SWP_NOSIZE | Native.SWP_NOZORDER | Native.SWP_NOACTIVATE);
    }

    /// <summary>The menu body without the shadow margin, in screen pixels.</summary>
    Native.RECT BodyRect()
    {
        Native.GetWindowRect(new WindowInteropHelper(this).Handle, out var r);
        int pad = (int)Math.Round(ShadowPad * VisualTreeHelper.GetDpi(this).DpiScaleX);
        return new Native.RECT { Left = r.Left + pad, Top = r.Top + pad, Right = r.Right - pad, Bottom = r.Bottom - pad };
    }

    void SelectFirst()
    {
        for (int i = 0; i < View.Items.Count; i++)
            if (View.Items[i].IsSelectable) { View.SetSelected(i); return; }
    }

    void OnRowClicked(int index) => Activate(index);

    void OnRowHovered(int index)
    {
        var p = Mouse.GetPosition(this);
        if (p == _lastMouse && View.SelectedIndex >= 0 && Root.IsKeyboardDriven) return;
        Root.IsKeyboardDriven = false;
        var item = View.Items[index];
        if (_child != null && _childIndex != index) CloseChild();
        if (!item.IsSelectable)
        {
            View.SetSelected(-1);
            return;
        }
        // Moving back into a parent menu clears the child's highlight.
        if (_child != null) _child.View.SetSelected(-1);
        View.SetSelected(index);
        if (item.Submenu != null && _child == null)
        {
            _pendingSubmenu = index;
            _submenuTimer.Stop();
            _submenuTimer.Start();
        }
        _parent?.MarkSubmenuFocus(this);
    }

    internal bool IsKeyboardDriven { get; set; }

    void MarkSubmenuFocus(MacMenuWindow child)
    {
        if (_child == child && _childIndex >= 0) View.SetSelected(_childIndex, true);
        _parent?.MarkSubmenuFocus(this);
    }

    void OpenSubmenu(int index, bool selectFirst)
    {
        var item = View.Items[index];
        if (item.Submenu == null || item.Submenu.Count == 0) return;
        if (_child != null && _childIndex == index)
        {
            if (selectFirst) { _child.SelectFirst(); View.SetSelected(index, true); }
            return;
        }
        CloseChild();
        _childIndex = index;
        _child = new MacMenuWindow(item.Submenu, this) { Owner = this };
        var body = BodyRect();
        double scale = VisualTreeHelper.GetDpi(this).DpiScaleX;
        int gap = (int)Math.Round(2 * scale), w = (int)Math.Ceiling(_child.View.MenuWidth * scale);
        int x = body.Right + gap;
        int y = body.Top + (int)Math.Round((View.RowTop(index) - MacMenuView.Padding) * scale);
        // the menu's own monitor: its right edge already counts as the next monitor over
        var (wa, _) = Native.MonitorAt(new Native.POINT { X = body.Left, Y = body.Top });
        if (x + w > wa.Right) x = body.Left - gap - w;
        _child.ShowAt(new Native.POINT { X = x, Y = y });
        if (selectFirst)
        {
            _child.SelectFirst();
            View.SetSelected(index, true);
        }
    }

#if DEBUG
    internal MacMenuWindow? OpenFirstSubmenu()
    {
        for (int i = 0; i < View.Items.Count; i++)
            if (View.Items[i].Submenu is { Count: > 0 }) { OpenSubmenu(i, false); return _child; }
        return null;
    }
#endif

    void CloseChild()
    {
        if (_child == null) return;
        _child.CloseChild();
        _child._closing = true;
        _child.Close();
        _child = null;
        _childIndex = -1;
    }

    DateTime _shownAt;
    bool _activates;
    IntPtr _mouseHook, _keyHook, _foregroundHook;
    Native.HookProc? _mouseHookProc, _keyHookProc; // kept alive while the hooks are installed
    Native.WinEventProc? _foregroundProc;
    readonly HashSet<uint> _swallowedKeys = new(), _heldAtOpen = new();
    bool _altOrWinPressed;
    /// <summary>Debug tests and KAURI_TRACE: why the menu opened and closed.</summary>
    public static Action<string>? Trace;

    /// <summary>
    /// Watches input the way a system menu does: a mouse press outside its windows or another
    /// window taking the foreground closes it, and keys go to the menu instead of the app in front.
    /// </summary>
    void StartInputHooks()
    {
        _mouseHookProc = (code, wParam, lParam) =>
        {
            int msg = (int)wParam;
            if (code >= 0 && msg is Native.WM_LBUTTONDOWN or Native.WM_RBUTTONDOWN or Native.WM_MBUTTONDOWN or Native.WM_XBUTTONDOWN)
            {
                var pt = System.Runtime.InteropServices.Marshal.PtrToStructure<Native.POINT>(lParam);
                if (!ContainsScreenPoint(pt))
                {
                    Trace?.Invoke($"click outside at {pt.X},{pt.Y}");
                    Dispatcher.BeginInvoke(CloseAll);
                }
            }
            return Native.CallNextHookEx(_mouseHook, code, wParam, lParam);
        };
        _keyHookProc = (code, wParam, lParam) =>
        {
            if (code >= 0 && OnHookKey((int)wParam, System.Runtime.InteropServices.Marshal.PtrToStructure<Native.KBDLLHOOKSTRUCT>(lParam)))
                return (IntPtr)1;
            return Native.CallNextHookEx(_keyHook, code, wParam, lParam);
        };
        _foregroundProc = (_, _, hwnd, _, _, _, _) =>
        {
            Native.GetWindowThreadProcessId(hwnd, out var pid);
            if (pid == Environment.ProcessId) return;
            Trace?.Invoke($"foreground moved to {Native.Describe(hwnd)}");
            CloseAll();
        };
        // a key already down (the hot key's own, auto-repeating) belongs to the app in front
        for (uint vk = 0x08; vk <= 0xFE; vk++)
            if (!Native.IsModifierKey(vk) && Native.IsKeyDown((int)vk)) _heldAtOpen.Add(vk);
        var module = Native.GetModuleHandleW(null);
        _mouseHook = Native.SetWindowsHookExW(Native.WH_MOUSE_LL, _mouseHookProc, module, 0);
        if (!_activates)
        {
            _keyHook = Native.SetWindowsHookExW(Native.WH_KEYBOARD_LL, _keyHookProc, module, 0);
            if (_keyHook == IntPtr.Zero) Trace?.Invoke($"keyboard hook failed, error {System.Runtime.InteropServices.Marshal.GetLastWin32Error()}");
        }
        _foregroundHook = Native.SetWinEventHook(Native.EVENT_SYSTEM_FOREGROUND, Native.EVENT_SYSTEM_FOREGROUND, IntPtr.Zero, _foregroundProc, 0, 0, 0);
        Closed += (_, _) =>
        {
            if (_mouseHook != IntPtr.Zero) Native.UnhookWindowsHookEx(_mouseHook);
            if (_keyHook != IntPtr.Zero) Native.UnhookWindowsHookEx(_keyHook);
            if (_foregroundHook != IntPtr.Zero) Native.UnhookWinEvent(_foregroundHook);
            _mouseHook = _keyHook = _foregroundHook = IntPtr.Zero;
        };
    }

    /// <summary>
    /// Runs inside the low-level hook, so it only decides and queues: true swallows the key. Only
    /// keys the menu uses are swallowed; modifiers, Caps Lock, media keys and the registered
    /// shortcuts pass. Alt or Win pressed while the menu is open (Alt+Tab, Win+D) closes it.
    /// </summary>
    bool OnHookKey(int msg, Native.KBDLLHOOKSTRUCT k)
    {
        if (k.dwExtraInfo == Native.KauriInputTag || _closing) return false;
        bool down = msg is Native.WM_KEYDOWN or Native.WM_SYSKEYDOWN;
        uint vk = k.vkCode;
        if (Native.IsModifierKey(vk))
        {
            if (down && vk is 0xA4 or 0x5B or 0x5C) _altOrWinPressed = true; // left Alt, Win; right Alt is AltGr
            return false;
        }
        if (!down)
        {
            _heldAtOpen.Remove(vk);
            return _swallowedKeys.Remove(vk);
        }
        if (_heldAtOpen.Contains(vk) || HotKeyService.Shared.IsHotKey(vk)) return false;
        if (_altOrWinPressed && (Native.IsKeyDown(0xA4) || Native.IsKeyDown(0x5B) || Native.IsKeyDown(0x5C)))
        {
            Dispatcher.BeginInvoke(CloseAll);
            return false;
        }
        bool ctrl = Native.IsKeyDown(0x11) && !Native.IsKeyDown(0xA5); // AltGr also reports Ctrl
        var key = KeyInterop.KeyFromVirtualKey((int)vk);
        var text = ctrl ? null : Native.KeyText(vk, k.scanCode);
        if (!IsMenuKey(key) && string.IsNullOrEmpty(text)) return false;
        _swallowedKeys.Add(vk);
        Dispatcher.BeginInvoke(() =>
        {
            if (_closing) return;
            Trace?.Invoke($"key {key}{(ctrl ? " with Ctrl" : "")}, selected {Deepest.View.SelectedIndex}");
            if (!OnKey(key, ctrl) && !string.IsNullOrEmpty(text)) OnText(text);
        }, DispatcherPriority.Input);
        return true;
    }

    static bool IsMenuKey(Key key) =>
        key is Key.Escape or Key.Up or Key.Down or Key.Left or Key.Right or Key.Enter or Key.Space || KeyChar(key) != null;

    /// <summary>True if the screen point (physical pixels) is inside this menu or one of its submenus.</summary>
    bool ContainsScreenPoint(Native.POINT pt)
    {
        for (var m = this; m != null; m = m._child)
        {
            var hwnd = new WindowInteropHelper(m).Handle;
            if (hwnd == IntPtr.Zero || !Native.GetWindowRect(hwnd, out var r)) continue;
            // The window includes a transparent margin for the shadow; it is not part of the menu.
            int pad = (int)(ShadowPad * VisualTreeHelper.GetDpi(m).DpiScaleX);
            if (pt.X >= r.Left + pad && pt.X < r.Right - pad && pt.Y >= r.Top + pad && pt.Y < r.Bottom - pad)
                return true;
        }
        return false;
    }

    public void CloseAll()
    {
        var root = Root;
        if (root._closing) return;
        root._closing = true;
        root.CloseChild();
        root.Close();
        root._popUpOwner?.Activate();
        root.MenuClosed?.Invoke();
    }

    void Activate(int index)
    {
        var item = View.Items[index];
        if (!item.IsSelectable) return;
        if (item.Submenu != null)
        {
            OpenSubmenu(index, false);
            return;
        }
        var action = item.Action;
        Trace?.Invoke($"picked \"{item.PlainTitle}\", foreground {Native.Describe(Native.GetForegroundWindow())}");
        CloseAll();
        if (action != null) Application.Current.Dispatcher.BeginInvoke(action, DispatcherPriority.Input);
    }

    void Move(MacMenuWindow m, int dir)
    {
        var items = m.View.Items;
        int n = items.Count;
        int i = m.View.SelectedIndex;
        for (int step = 0; step < n; step++)
        {
            i = i < 0 ? (dir > 0 ? 0 : n - 1) : (i + dir + n) % n;
            if (items[i].IsSelectable)
            {
                if (m._child != null && m._childIndex != i) m.CloseChild();
                m.View.SetSelected(i);
                return;
            }
        }
    }

    /// <summary>A key from the hook; false if the menu has no use for it.</summary>
    bool OnKey(Key key, bool ctrl)
    {
        IsKeyboardDriven = true;
        var m = Deepest;
        switch (key)
        {
            case Key.Escape when _query.Length > 0:
                SetQuery("");
                return true;
            case Key.Back:
                if (_query.Length > 0)
                {
                    var info = new StringInfo(_query);
                    SetQuery(info.SubstringByTextElements(0, info.LengthInTextElements - 1));
                }
                return true;
            case Key.Escape:
                if (m._parent != null)
                {
                    var p = m._parent;
                    var idx = p._childIndex;
                    p.CloseChild();
                    p.View.SetSelected(idx);
                }
                else CloseAll();
                return true;
            case Key.Down: Move(m, 1); return true;
            case Key.Up: Move(m, -1); return true;
            case Key.Right:
                if (m.View.SelectedIndex >= 0 && m.View.Items[m.View.SelectedIndex].Submenu != null)
                    m.OpenSubmenu(m.View.SelectedIndex, true);
                return true;
            case Key.Left:
                if (m._parent != null)
                {
                    var p = m._parent;
                    var idx = p._childIndex;
                    p.CloseChild();
                    p.View.SetSelected(idx);
                }
                return true;
            case Key.Enter:
            case Key.Space when _query.Length == 0:
                if (m.View.SelectedIndex >= 0)
                {
                    var it = m.View.Items[m.View.SelectedIndex];
                    if (it.Submenu != null) m.OpenSubmenu(m.View.SelectedIndex, true);
                    else m.Activate(m.View.SelectedIndex);
                }
                return true;
        }
        // Key equivalents: ⌘(Ctrl)+key, or the bare digit for numbered history items.
        // while searching, bare digits are part of the query
        var ch = KeyChar(key);
        if (ch != null && (ctrl || _query.Length == 0))
        {
            var target = FindKeyEquivalent(m, ch, ctrl);
            if (target.menu != null)
            {
                target.menu.Activate(target.index);
                return true;
            }
        }
        return false;
    }

    static (MacMenuWindow? menu, int index) FindKeyEquivalent(MacMenuWindow m, string ch, bool ctrl)
    {
        for (var w = m; w != null; w = w._parent)
            for (int i = 0; i < w.View.Items.Count; i++)
            {
                var it = w.View.Items[i];
                if (it.KeyEquivalent == ch && it.IsSelectable && (ctrl || char.IsDigit(ch[0]))) return (w, i);
            }
        return (null, -1);
    }

    static string? KeyChar(Key key) => key switch
    {
        >= Key.D0 and <= Key.D9 => ((char)('0' + (key - Key.D0))).ToString(),
        >= Key.NumPad0 and <= Key.NumPad9 => ((char)('0' + (key - Key.NumPad0))).ToString(),
        Key.OemComma => ",",
        _ => null,
    };

    /// <summary>Typed text searches history and snippets (title and content) of the root menu.</summary>
    void OnText(string text)
    {
        if (char.IsControl(text[0])) return;
        if (_query.Length == 0 && string.IsNullOrWhiteSpace(text)) return;
        SetQuery(_query + text);
    }

    /// <summary>Replaces the menu with the items that match <paramref name="query"/>, best first; empty restores it.</summary>
    void SetQuery(string query)
    {
        _query = query;
        CloseChild();
        List<MacMenuItem> items;
        if (query.Length == 0) items = _allItems.ToList();
        else
        {
            var found = Searchable(_allItems)
                .Select(it => (it, score: FuzzyMatch.Score(query, it.SearchText!)))
                .Where(r => r.score != null)
                .OrderByDescending(r => r.score) // stable: equal scores keep the menu's order
                .Take(MaxSearchResults)
                .Select(r => SearchResult(r.it))
                .ToList();
            items = new List<MacMenuItem> { MacMenuItem.Header($"Search: {query}") };
            if (found.Count == 0) items.Add(MacMenuItem.Header("No matches"));
            items.AddRange(found);
        }
        Trace?.Invoke($"search \"{query}\": {items.Count(i => i.IsSelectable)} item(s)");
        ReplaceView(items);
        SelectFirst();
    }

    static IEnumerable<MacMenuItem> Searchable(IEnumerable<MacMenuItem> items)
    {
        foreach (var it in items)
        {
            if (it.Submenu != null)
                foreach (var sub in Searchable(it.Submenu)) yield return sub;
            else if (it.SearchText != null && it.IsSelectable) yield return it;
        }
    }

    static MacMenuItem SearchResult(MacMenuItem it) => new()
    {
        Title = it.Title,
        Glyph = it.Glyph,
        Image = it.Image,
        ImageIsTemplate = it.ImageIsTemplate,
        ImageSize = it.ImageSize,
        Swatch = it.Swatch,
        ToolTip = it.ToolTip,
        Action = it.Action,
    };

    /// <summary>Swaps the menu body in place, keeping its top-left corner on screen.</summary>
    void ReplaceView(IReadOnlyList<MacMenuItem> items)
    {
        View.RowHovered -= OnRowHovered;
        View.RowClicked -= OnRowClicked;
        // never narrower than the full menu, so the menu does not jump around while typing
        View = new MacMenuView(items, minWidth: View.MenuWidth);
        View.RowHovered += OnRowHovered;
        View.RowClicked += OnRowClicked;
        Content = BuildHost(View);
        var body = BodyRect();
        Place(new Native.POINT { X = body.Left, Y = body.Top }, false, null);
    }
}
