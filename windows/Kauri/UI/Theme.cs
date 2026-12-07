using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Kauri.Core;
using Microsoft.Win32;

namespace Kauri.UI;

/// <summary>
/// The greekbot design system shared with Tremithia: monochrome accent, grey ground,
/// flat cards, capsule buttons. Two looks (Ledger Glass, Onyx), light and dark follow Windows.
/// </summary>
public static class Theme
{
    public static bool? ForcedDark { get; set; }

    public static bool IsDark
    {
        get
        {
            if (ForcedDark is bool b) return b;
            try
            {
                using var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
                return k?.GetValue("AppsUseLightTheme") is int v && v == 0;
            }
            catch { return false; }
        }
    }

    public static event Action? Changed;

    public static void Watch()
    {
        AppSettings.Changed += n => { if (n == nameof(AppSettings.Look)) Changed?.Invoke(); };
        SystemEvents.UserPreferenceChanged += (_, e) =>
        {
            if (e.Category is UserPreferenceCategory.General or UserPreferenceCategory.Color or UserPreferenceCategory.VisualStyle)
            {
                Application.Current?.Dispatcher.BeginInvoke(() => Changed?.Invoke());
            }
        };
    }

    public static SolidColorBrush Brush(byte r, byte g, byte b, double a = 1)
    {
        var br = new SolidColorBrush(Color.FromArgb((byte)Math.Round(a * 255), r, g, b));
        br.Freeze();
        return br;
    }

    public static SolidColorBrush Brush(Color c)
    {
        var br = new SolidColorBrush(c);
        br.Freeze();
        return br;
    }

    public static SolidColorBrush Gray(byte v, double a = 1) => Brush(v, v, v, a);

    // ---- Look (greekbot design tokens, as in Tremithia's styles.css) ----

    static AppLook Look => AppSettings.Shared.Look;
    static bool Onyx => Look == AppLook.Onyx;

    /// <summary>Redraw every window after the look changes in Settings.</summary>
    public static void Refresh() => Application.Current?.Dispatcher.BeginInvoke(() => Changed?.Invoke());

    static Color Rgb(uint rgb, double a = 1) => Color.FromArgb((byte)Math.Round(a * 255), (byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb);
    static SolidColorBrush Hex(uint rgb, double a = 1) => Brush(Rgb(rgb, a));

    /// <summary>Picks a token by look and appearance: Ledger light, Ledger dark, Onyx light, Onyx dark.</summary>
    static T Pick<T>(T ledgerLight, T ledgerDark, T onyxLight, T onyxDark) =>
        Onyx ? (IsDark ? onyxDark : onyxLight) : (IsDark ? ledgerDark : ledgerLight);

    public static SolidColorBrush Bg => Pick(Hex(0xF2F2F7), Hex(0x000000), Hex(0xF2F2F4), Hex(0x000000));
    public static SolidColorBrush Surface => Pick(Hex(0xFFFFFF), Hex(0x1C1C1E), Hex(0xFFFFFF), Hex(0x111113));
    public static SolidColorBrush Surface2 => Pick(Hex(0x767680, .12), Hex(0x767680, .26), Hex(0xEFEFF2), Hex(0x1F1F22));
    public static SolidColorBrush Text => IsDark ? Hex(0xFFFFFF) : Hex(0x000000);
    public static SolidColorBrush Text2 => Pick(Hex(0x636366), Hex(0xA1A1A8), Hex(0x636366), Hex(0x8A8A8E));
    public static SolidColorBrush Text3 => Pick(Hex(0xB4B4B9), Hex(0x5A5A5F), Hex(0xC7C7CC), Hex(0x48484A));
    public static SolidColorBrush Sep => Pick(Hex(0x3C3C43, .18), Hex(0x787880, .36), Hex(0x000000, .08), Hex(0xFFFFFF, .08));
    public static SolidColorBrush AccentSoft => Pick(Hex(0x000000, .07), Hex(0xFFFFFF, .1), Hex(0x000000, .06), Hex(0xFFFFFF, .1));
    public static SolidColorBrush Ok => Pick(Hex(0x1E7B34), Hex(0x30D158), Hex(0x1E7B34), Hex(0x34C759));
    public static SolidColorBrush Bad => Pick(Hex(0xD70015), Hex(0xFF6961), Hex(0xC4161C), Hex(0xFF6961));
    public static SolidColorBrush BadSoft => Pick(Hex(0xD70015, .1), Hex(0xFF6961, .18), Hex(0xFCECEC), Hex(0xFF6961, .12));
    public static SolidColorBrush Track => Pick(Hex(0xE3E3E8), Hex(0x39393D), Hex(0xE4E4E8), Hex(0x2A2A2E));
    public static SolidColorBrush Switch => IsDark ? Hex(0x30D158) : Hex(0x34C759);
    public static SolidColorBrush Hover => IsDark ? Hex(0xFFFFFF, .05) : Hex(0x000000, .05);
    public static SolidColorBrush Press => IsDark ? Hex(0xFFFFFF, .09) : Hex(0x000000, .09);
    /// <summary>Hover on a soft (surface-2) button: text at 14%.</summary>
    public static SolidColorBrush SoftHover => IsDark ? Hex(0xFFFFFF, .14) : Hex(0x000000, .14);
    public static SolidColorBrush Pill => Pick(Hex(0x000000, .07), Hex(0xFFFFFF, .12), Hex(0x000000), Hex(0xFFFFFF, .14));
    public static SolidColorBrush PillFg => Onyx ? Hex(0xFFFFFF) : Text;
    public static SolidColorBrush SegOn => Pick(Hex(0xFFFFFF), Hex(0x636366), Hex(0xFFFFFF), Hex(0x3A3A3E));
    /// <summary>Onyx draws a hairline edge around every surface; Ledger cards sit flat.</summary>
    public static SolidColorBrush? Line => Onyx ? (IsDark ? Hex(0xFFFFFF, .07) : Hex(0x000000, .05)) : null;
    public static SolidColorBrush GlassEdge => IsDark ? Hex(0x000000, .6) : Hex(0x000000, .14);

    public static double CardRadius => Onyx ? 18 : 20;
    public const double InRadius = 14;
    public const double SmallRadius = 10;
    public const double PillRadius = 999;

    /// <summary>Onyx's warm light at the top left of a window, or null.</summary>
    public static Brush? Glow
    {
        get
        {
            if (!Onyx) return null;
            var b = new RadialGradientBrush
            {
                Center = new Point(0.22, -0.08),
                GradientOrigin = new Point(0.22, -0.08),
                RadiusX = 0.6,
                RadiusY = 0.4,
                GradientStops =
                {
                    new GradientStop(IsDark ? Rgb(0xD6C4AA, .3) : Rgb(0xBEA887, .2), 0),
                    new GradientStop(IsDark ? Rgb(0xD6C4AA, 0) : Rgb(0xBEA887, 0), 0.62),
                },
            };
            b.Freeze();
            return b;
        }
    }

    // ---- Accent: monochrome, colour carries meaning only ----

    public static Color AccentColor => IsDark ? Colors.White : Colors.Black;
    public static Color AccentFillColor => AccentColor;
    public static SolidColorBrush Accent => Brush(AccentColor);
    public static SolidColorBrush ControlAccent => Accent;
    public static SolidColorBrush AccentPressed => Brush(Mix(AccentColor, IsDark ? Colors.Black : Colors.White, 0.2));
    public static Brush OnAccent => IsDark ? Brushes.Black : Brushes.White;

    public static Color Mix(Color a, Color b, double t) => Color.FromRgb(
        (byte)(a.R + (b.R - a.R) * t), (byte)(a.G + (b.G - a.G) * t), (byte)(a.B + (b.B - a.B) * t));

    // ---- Fonts ----
    static FontFamily? _family;

    public static FontFamily Font => _family ??= new FontFamily("Segoe UI Variable Text, Segoe UI, Yu Gothic UI, Microsoft YaHei UI");

    /// <summary>Segoe Fluent Icons (Windows 11) with MDL2 fallback (Windows 10).</summary>
    public static FontFamily Icons { get; } = new("Segoe Fluent Icons, Segoe MDL2 Assets");

    /// <summary>Map Clipy's macOS point sizes onto Windows type ramp sizes.</summary>
    public static double Size(double macSize) => macSize switch
    {
        <= 9.5 => 11,
        <= 10.5 => 11,
        <= 11.5 => 12,
        <= 13.5 => 14,
        _ => macSize + 1,
    };

    public static double TextScaleX => 1;
    public static double ScaleFor(double size) => 1;
    public static double MenuTextScaleX => 1;
    public static FontWeight TextWeight => FontWeights.Normal;

    static readonly Dictionary<string, BitmapImage> ImageCache = new();

    public static BitmapImage Image(string name)
    {
        if (ImageCache.TryGetValue(name, out var img)) return img;
        img = new BitmapImage();
        img.BeginInit();
        img.UriSource = new Uri($"pack://application:,,,/Assets/{name}.png");
        img.CacheOption = BitmapCacheOption.OnLoad;
        img.EndInit();
        img.Freeze();
        ImageCache[name] = img;
        return img;
    }

    // ---- Text ----
    public static Brush TextPrimary => Text;
    public static Brush TextSecondary => Text2;
    public static Brush TextTertiary => Text3;
    public static Brush TextDisabled => Text3;

    // ---- Menu palette (the .menu popover) ----
    public static class Menu
    {
        public static Brush Background => Surface;
        public static Brush Text => TextPrimary;
        public static Brush Disabled => TextDisabled;
        public static Brush Secondary => TextSecondary;
        public static Brush Separator => Sep;
        public static Brush Hover => Theme.Hover;
        public static Brush OpenSubmenuHighlight => Hover;
        public static Brush Border => GlassEdge;
        public static Brush InnerBorder => (Brush?)Line ?? Brushes.Transparent;
    }

    // ---- Window palette ----
    public static class Window
    {
        public static Brush Background => Bg;
        public static Brush Card => Surface;
        public static Brush CardBorder => (Brush?)Line ?? Brushes.Transparent;
        public static Brush Separator => Sep;
    }

    // ---- Control palette: soft fills, no borders ----
    public static class Control
    {
        public static Brush Fill => Surface2;
        public static Brush FillHover => SoftHover;
        public static Brush FillPressed => Press;
        public static Brush FillDisabled => Surface2;
        public static Brush InputFill => Surface2;
        public static Brush InputFillFocused => Surface;
        public static Brush Border => Brushes.Transparent;
        public static Brush BorderBottom => Brushes.Transparent;
        public static Brush InputBottom => Brushes.Transparent;
        public static Brush StrongBorder => Text3;
        public static Brush CheckFill => Brushes.Transparent;
    }
}
