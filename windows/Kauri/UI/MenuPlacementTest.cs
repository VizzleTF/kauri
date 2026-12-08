#if DEBUG
using System.IO;
using System.Windows;
using System.Windows.Interop;
using Kauri.Core;

namespace Kauri.UI;

/// <summary>
/// Debug check that a hot-key menu opens at the pointer and stays on screen, on every monitor
/// whatever its scale. Usage: Kauri.exe --menu-place-test --out result.txt (with KAURI_DATA_DIR set).
/// It moves no pointer and sends no input: menus open at given points, as the hot key does.
/// </summary>
public static class MenuPlacementTest
{
    public static async void Run(string outPath)
    {
        var log = new List<string>();
        int checks = 0, passed = 0;
        AppSettings.Load();
        Database.Open();
        DevTools.Seed();
        foreach (var screen in System.Windows.Forms.Screen.AllScreens)
        {
            var wa = screen.WorkingArea;
            log.Add($"{screen.DeviceName} work area ({wa.Left},{wa.Top})-({wa.Right},{wa.Bottom})");
            var points = new (string Name, int X, int Y)[]
            {
                ("middle", wa.Left + wa.Width / 2, wa.Top + wa.Height / 3),
                ("bottom left", wa.Left + 40, wa.Bottom - 40),
                ("bottom right", wa.Right - 40, wa.Bottom - 40),
                ("top right", wa.Right - 10, wa.Top + 10),
            };
            foreach (var (name, x, y) in points)
            {
                MenuManager.Shared.PopUp(MenuType.Main, new Native.POINT { X = x, Y = y });
                await Task.Delay(400);
                var menu = Application.Current.Windows.OfType<MacMenuWindow>().FirstOrDefault(w => w.IsVisible);
                checks++;
                if (menu == null) { log.Add($"  {name} ({x},{y}): FAIL, no menu"); continue; }
                var body = Body(menu);
                // The pointer sits at a corner or on an edge of the menu, and the menu fits the work area.
                bool atPointer = x >= body.Left - 2 && x <= body.Right + 2 && y >= body.Top - 2 && y <= body.Bottom + 2
                    && (Math.Abs(body.Top - y) <= 2 || Math.Abs(body.Bottom - y) <= 2 || body.Top == wa.Top);
                bool onScreen = Inside(body, wa);
                bool ok = atPointer && onScreen;
                string sub = "";
                if (ok && menu.OpenFirstSubmenu() is { } child)
                {
                    await Task.Delay(300);
                    var cb = Body(child);
                    bool beside = Math.Abs(cb.Left - body.Right) <= 8 || Math.Abs(body.Left - cb.Right) <= 8;
                    bool subOk = beside && Inside(cb, wa);
                    sub = $", submenu ({cb.Left},{cb.Top})-({cb.Right},{cb.Bottom}) beside={beside} on screen={Inside(cb, wa)}";
                    ok &= subOk;
                }
                if (ok) passed++;
                log.Add($"  {name} ({x},{y}): {(ok ? "ok" : "FAIL")}, menu ({body.Left},{body.Top})-({body.Right},{body.Bottom}) at pointer={atPointer} on screen={onScreen}{sub}");
                menu.CloseAll();
                await Task.Delay(200);
            }
        }
        log.Add($"{passed}/{checks} menus opened at the pointer and fit the screen");
        File.WriteAllLines(outPath, log);
        Application.Current.Shutdown(passed == checks ? 0 : 1);
    }

    /// <summary>The menu body in physical pixels, without the transparent shadow margin.</summary>
    static System.Drawing.Rectangle Body(MacMenuWindow w)
    {
        Native.GetWindowRect(new WindowInteropHelper(w).Handle, out var r);
        int pad = (int)Math.Round(MacMenuWindow.ShadowPad * System.Windows.Media.VisualTreeHelper.GetDpi(w).DpiScaleX);
        return System.Drawing.Rectangle.FromLTRB(r.Left + pad, r.Top + pad, r.Right - pad, r.Bottom - pad);
    }

    static bool Inside(System.Drawing.Rectangle r, System.Drawing.Rectangle area) =>
        r.Left >= area.Left - 1 && r.Top >= area.Top - 1 && r.Right <= area.Right + 1 && r.Bottom <= area.Bottom + 1;
}
#endif
