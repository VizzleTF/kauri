using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Kauri.Core;

namespace Kauri.UI;

public enum MenuType { Main, History, Snippet }

/// <summary>Port of Clipy's MenuManager: builds the status/hot-key menus from history and snippets.</summary>
public sealed class MenuManager
{
    public static MenuManager Shared { get; } = new();
    const int MaxKeyEquivalents = 10;
    MacMenuWindow? _open;

    public Action? ClearHistory { get; set; }
    public Action? EditSnippets { get; set; }
    public Action? OpenSettings { get; set; }
    public Action? Quit { get; set; }

    static AppSettings S => AppSettings.Shared;
    int FirstIndex => S.StartsMenuItemTitlesAtZero ? 0 : 1;

    // ---------------- Popup ----------------

    internal void PopUp(MenuType type, Native.POINT? at = null, bool anchorBottom = false)
    {
        var folders = Database.Shared.FetchFolders();
        var items = type switch
        {
            MenuType.History => HistoryItems(),
            MenuType.Snippet => SnippetItems(folders),
            _ => MainMenuItems(folders),
        };
        Show(items, at, anchorBottom);
    }

    public void PopUpSnippetFolder(Guid folderId)
    {
        var folder = Database.Shared.FetchFolders().FirstOrDefault(f => f.Id == folderId);
        if (folder == null) return;
        var items = new List<MacMenuItem> { MacMenuItem.Header(folder.Title) };
        int index = FirstIndex;
        foreach (var s in folder.Snippets.Where(s => s.IsEnabled))
            items.Add(SnippetItem(s, index++));
        Show(items, null, false);
    }

    void Show(List<MacMenuItem> items, Native.POINT? at, bool anchorBottom)
    {
        _open?.CloseAll();
        // NSMenu with no items never appears (e.g. the snippet hot key with no snippet folders).
        if (items.Count == 0 || items.All(i => i.IsSeparator)) return;
        var fg = Native.GetForegroundWindow();
        PasteService.Shared.TargetWindow = PasteService.Shared.TargetFor(fg);
        // like a context menu, one with no room below its point opens above it
        var (p, above) = at is { } a ? (a, a.Y) : HotKeyAnchor(fg);
        var w = new MacMenuWindow(items);
        w.MenuClosed += () => { if (_open == w) _open = null; };
        _open = w;
        // NSMenu.popUpHighlightingFirstItem is used for hot-key menus.
        w.ShowAt(p, anchorBottom, highlightFirst: at == null, flipAbove: above);
    }

    internal static Native.POINT Cursor()
    {
        Native.GetCursorPos(out var pt);
        return pt;
    }

    /// <summary>Under the text caret of the window in front, else at the mouse pointer; and the y to open upward from.</summary>
    static (Native.POINT At, int Above) HotKeyAnchor(IntPtr front)
    {
        var caret = Native.SystemCaret(front) ?? AutomationCaret(front);
        MacMenuWindow.Trace?.Invoke(caret is { } r ? $"caret at {r.Left},{r.Top}-{r.Bottom}" : "no caret, at the mouse pointer");
        if (caret is { } c) return (new Native.POINT { X = c.Left, Y = c.Bottom }, c.Top);
        var pt = Cursor();
        return (pt, pt.Y);
    }

    // Chromium and Firefox build their accessibility tree for the first UI Automation client that asks, which slows them down
    static readonly HashSet<string> NoAutomationClasses = ["Chrome_WidgetWin_1", "MozillaWindowClass"];

    /// <summary>The caret of apps that draw their own (Windows Terminal), through UI Automation.</summary>
    static Native.RECT? AutomationCaret(IntPtr front)
    {
        if (front == IntPtr.Zero || NoAutomationClasses.Contains(Native.ClassName(front))) return null;
        var task = Task.Run(() =>
        {
            var focused = System.Windows.Automation.AutomationElement.FocusedElement;
            if (!focused.TryGetCurrentPattern(System.Windows.Automation.TextPattern.Pattern, out var pattern)) return (Rect?)null;
            var ranges = ((System.Windows.Automation.TextPattern)pattern).GetSelection();
            if (ranges.Length == 0) return null;
            var rects = ranges[0].GetBoundingRectangles();
            if (rects.Length == 0)
            {
                // an empty selection is the caret; terminals give it a rectangle only once it covers a character
                var ch = ranges[0].Clone();
                ch.ExpandToEnclosingUnit(System.Windows.Automation.Text.TextUnit.Character);
                rects = ch.GetBoundingRectangles();
            }
            return rects.Length > 0 ? rects[0] : null;
        });
        Rect r;
        try
        {
            // the app in front answers these calls and may hang: then the mouse pointer it is
            if (!task.Wait(250) || task.Result is not { } found) return null;
            r = found;
        }
        catch (AggregateException) { return null; }
        Native.GetWindowRect(front, out var win);
        double cx = r.X + r.Width / 2, cy = r.Y + r.Height / 2;
        if (cx < win.Left || cx > win.Right || cy < win.Top || cy > win.Bottom) return null;
        return new Native.RECT { Left = (int)r.Left, Top = (int)r.Top, Right = (int)r.Right, Bottom = (int)r.Bottom };
    }

    // ---------------- Builders ----------------

    public List<MacMenuItem> MainMenuItems(List<SnippetFolder> folders)
    {
        var menu = new List<MacMenuItem>();
        if (S.ShowsSnippetsAboveHistory)
        {
            var before = menu.Count;
            AddSnippetItems(menu, folders);
            menu.Add(MacMenuItem.Separator());
        }
        AddHistoryItems(menu);
        if (!S.ShowsSnippetsAboveHistory)
        {
            menu.Add(MacMenuItem.Separator());
            AddSnippetItems(menu, folders);
        }
        menu.Add(MacMenuItem.Separator());
        if (S.ShowsClearHistoryMenuItem)
            menu.Add(new MacMenuItem { Title = "Clear History", Glyph = "\uE74D", Action = () => ClearHistory?.Invoke() });
        menu.Add(new MacMenuItem { Title = "Edit Snippets…", Glyph = "\uE70F", Action = () => EditSnippets?.Invoke() });
        menu.Add(new MacMenuItem { Title = "Settings…", Glyph = "\uE713", KeyEquivalent = ",", Action = () => OpenSettings?.Invoke() });
        menu.Add(MacMenuItem.Separator());
        menu.Add(new MacMenuItem { Title = "Quit " + AppInfo.Name, Glyph = "\uE7E8", Action = () => Quit?.Invoke() });
        return menu;
    }

    public List<MacMenuItem> HistoryItems()
    {
        var menu = new List<MacMenuItem>();
        AddHistoryItems(menu);
        return menu;
    }

    public List<MacMenuItem> SnippetItems(List<SnippetFolder> folders)
    {
        // an empty NSMenu never appears, so the shortcut seemed dead until a snippet existed
        if (!folders.Any(f => f.IsEnabled))
            return new List<MacMenuItem>
            {
                MacMenuItem.Header("No snippets yet"),
                new() { Title = "Edit Snippets…", Glyph = "", Action = () => EditSnippets?.Invoke() },
            };
        var menu = new List<MacMenuItem>();
        AddSnippetItems(menu, folders);
        return menu;
    }

    static MacMenuItem FolderItem(string title)
    {
        var item = new MacMenuItem { Title = title, Submenu = new List<MacMenuItem>() };
        if (S.ShowsIconsInMenu)
        {
            item.Glyph = "\uE8B7"; // Folder
        }
        return item;
    }

    void AddHistoryItems(List<MacMenuItem> menu)
    {
        int placeInLine = S.InlineMenuItemLimit;
        int placeInsideFolder = Math.Max(1, S.FolderMenuItemLimit);
        menu.Add(MacMenuItem.Header("History"));

        int firstIndex = FirstIndex;
        int listNumber = firstIndex;
        int subMenuCount = placeInLine;
        var details = Database.Shared.FetchHistoryDetails(!S.ReordersClipsAfterPasting, S.ShowsImagesInMenu || S.ShowsColorPreviewInMenu, S.MaximumHistoryCount);
        int total = details.Count;
        MacMenuItem? currentFolder = null;
        for (int i = 0; i < total; i++)
        {
            var d = details[i];
            if (placeInLine < 1 || placeInLine - 1 < i)
            {
                if (i == subMenuCount)
                {
                    int first = firstIndex + subMenuCount;
                    int count = Math.Min(placeInsideFolder, total - subMenuCount);
                    currentFolder = FolderItem($"{first} - {first + count - 1}");
                    currentFolder.Range = (first, first + count - 1);
                    menu.Add(currentFolder);
                    listNumber = firstIndex;
                }
                currentFolder?.Submenu!.Add(ClipItem(d, i, listNumber));
                listNumber++;
            }
            else
            {
                menu.Add(ClipItem(d, i, listNumber));
                listNumber++;
            }
            if (i + 1 == subMenuCount + placeInsideFolder) subMenuCount += placeInsideFolder;
        }
    }

    MacMenuItem ClipItem(HistoryDetail detail, int index, int listNumber)
    {
        var h = detail.History;
        string? key = null;
        if (S.AddsNumericKeyEquivalents && index < MaxKeyEquivalents)
        {
            int n = S.StartsMenuItemTitlesAtZero ? index : index + 1;
            if (n == MaxKeyEquivalents) n = 0;
            key = n.ToString();
        }
        var item = new MacMenuItem
        {
            Title = h.TypedTitle,
            Number = S.MarksMenuItemsWithNumbers ? listNumber : null,
            KeyEquivalent = key,
            ToolTip = S.ShowsToolTipsOnMenuItems ? TextUtil.Prefix(h.Title, S.MaximumToolTipLength) : null,
            SearchText = h.Title,
            Action = () => PasteService.Shared.PasteHistory(h.Id),
        };
        if (detail.Thumbnail is { } t)
        {
            if (t.Kind == "image" && S.ShowsImagesInMenu)
            {
                try
                {
                    var bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.StreamSource = new MemoryStream(t.Data);
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.EndInit();
                    bmp.Freeze();
                    item.Image = bmp;
                    item.ImageSize = AspectFit(bmp.PixelWidth, bmp.PixelHeight, S.ThumbnailWidth, S.ThumbnailHeight);
                }
                catch { }
            }
            else if (t.Kind == "colorCode" && S.ShowsColorPreviewInMenu && ColorCode.TryParse(Encoding.UTF8.GetString(t.Data), out var c))
            {
                item.Swatch = c;
                item.ImageSize = AspectFit(20, 20, S.ThumbnailWidth, S.ThumbnailHeight);
            }
        }
        return item;
    }

    /// <summary>Port of NSImage.aspectFitImage: scales to fit inside the box, preserving aspect ratio.</summary>
    static Size AspectFit(double w, double h, double maxW, double maxH)
    {
        if (w <= 0 || h <= 0) return new Size(maxW, maxH);
        double r = Math.Min(maxW / w, maxH / h);
        return new Size(Math.Round(w * r), Math.Round(h * r));
    }

    void AddSnippetItems(List<MacMenuItem> menu, List<SnippetFolder> folders)
    {
        if (folders.Count == 0) return;
        menu.Add(MacMenuItem.Header("Snippet"));
        int firstIndex = FirstIndex;
        foreach (var f in folders.Where(f => f.IsEnabled))
        {
            var folderItem = FolderItem(f.Title);
            menu.Add(folderItem);
            int i = firstIndex;
            foreach (var s in f.Snippets.Where(s => s.IsEnabled))
                folderItem.Submenu!.Add(SnippetItem(s, i++));
        }
    }

    MacMenuItem SnippetItem(Snippet s, int listNumber)
    {
        var item = new MacMenuItem
        {
            Title = TextUtil.TrimmedMenuTitle(s.Title),
            Number = S.MarksMenuItemsWithNumbers ? listNumber : null,
            ToolTip = S.ShowsToolTipsOnMenuItems ? TextUtil.Prefix(s.Content, S.MaximumToolTipLength) : null,
            SearchText = s.Title + "\n" + s.Content,
            Action = () => PasteService.Shared.PasteText(s.Content),
        };
        if (S.ShowsIconsInMenu)
        {
            item.Glyph = "\uE8A5"; // Document
        }
        return item;
    }
}
