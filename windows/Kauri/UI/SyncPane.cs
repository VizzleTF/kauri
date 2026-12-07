using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Kauri.Core;
using Kauri.Sync;

namespace Kauri.UI;

/// <summary>The Sync pane of Settings: turn sync on, add and remove devices, choose what syncs.</summary>
public sealed class SyncPane : ContentControl
{
    static SyncEngine E => SyncEngine.Shared;
    readonly bool _dark;
    bool _busy;

    public SyncPane(bool dark)
    {
        _dark = dark;
        Rebuild();
        Loaded += (_, _) => { E.Changed += OnChanged; _ = E.RefreshDevices(); };
        Unloaded += (_, _) => E.Changed -= OnChanged;
    }

    void OnChanged() => Dispatcher.BeginInvoke(Rebuild);

    void Rebuild()
    {
        Content = E.IsOn ? OnView() : OffView();
        IsEnabled = !_busy;
    }

    static MacButton Button(string title, Action act, bool prominent = false, bool danger = false)
    {
        var b = new MacButton(title, prominent) { Danger = danger };
        b.Click += act;
        return b;
    }

    static StackPanel Cards(params FrameworkElement[] cards)
    {
        var s = new StackPanel();
        foreach (var c in cards) s.Children.Add(c);
        return s;
    }

    // ---------------- Off ----------------

    FrameworkElement OffView()
    {
        var server = new MacTextField(E.State.Server, "https://sync.example.com", 300);
        server.Committed += t => E.SetServer(t);
        var start = Button("Start Sync…", () => Run(async () =>
        {
            E.SetServer(server.Text);
            if (Confirm("Start Sync", "Kauri Clip will create a new sync chain on this server and show you its 24-word sync code.", "Start"))
                await E.CreateChain(server.Text);
        }), prominent: true);
        var byCode = Button("Join with a Pairing Code…", () => { E.SetServer(server.Text); JoinWithCode(server.Text); });
        var byWords = Button("Join with the Sync Code…", () => { E.SetServer(server.Text); JoinWithWords(server.Text); });

        return Cards(
            SettingsLayout.Card("Server", "Everything is encrypted on this PC before it leaves. The server sees neither your snippets nor their titles.",
                SettingsLayout.Row("Address", null, server)),
            SettingsLayout.Card("Start", null,
                SettingsLayout.Block(SettingsLayout.Buttons(start, byCode, byWords), 14, 6)));
    }

    // ---------------- On ----------------

    FrameworkElement OnView()
    {
        var (color, text) = E.Status switch
        {
            SyncEngine.SyncStatus.Synced => (Theme.Ok, "Up to date"),
            SyncEngine.SyncStatus.Syncing or SyncEngine.SyncStatus.Connecting => (Theme.Text2, E.Status == SyncEngine.SyncStatus.Syncing ? "Syncing…" : "Connecting…"),
            SyncEngine.SyncStatus.Offline => (Theme.Bad, "Offline, will retry"),
            _ => (Theme.Text3, "Sync is off"),
        };
        var status = new StackPanel { Orientation = Orientation.Horizontal };
        status.Children.Add(new System.Windows.Shapes.Ellipse { Width = 8, Height = 8, Fill = color, Margin = new Thickness(0, 0, 8, 0), VerticalAlignment = VerticalAlignment.Center });
        status.Children.Add(Mac.Text(text, 13, Theme.TextPrimary, FontWeights.SemiBold));

        var history = SettingsLayout.Toggle("Clipboard history", "Text only, up to 500 items. Confidential content and excluded apps are never synced.", E.State.SyncsHistory, E.SetSyncsHistory);
        var snippets = SettingsLayout.Toggle("Snippets and folders", null, true, _ => { });
        snippets.Switch!.IsEnabled = false;

        var rows = new List<FrameworkElement>();
        foreach (var d in E.Devices)
        {
            var tags = new List<string>();
            if (d.IsThisDevice) tags.Add("This PC");
            if (!d.IsPostQuantum) tags.Add("Not post-quantum");
            FrameworkElement? remove = null;
            if (!d.IsThisDevice)
            {
                var b = Button("Remove…", () => RemoveDevice(d), danger: true);
                b.Height = 30;
                remove = b;
            }
            var row = SettingsLayout.Row(d.Name, tags.Count > 0 ? string.Join(" · ", tags) : null, remove);
            rows.Add(row);
        }
        rows.Add(SettingsLayout.Block(SettingsLayout.Buttons(Button("Add a Device…", AddDevice)), 12, 4));

        return Cards(
            SettingsLayout.Card("Status", null,
                SettingsLayout.Row(E.Status == SyncEngine.SyncStatus.Offline && E.LastError != null ? E.LastError : E.State.Server, null, status)),
            SettingsLayout.Card("What syncs", null, snippets, history),
            SettingsLayout.Card("Devices", null, rows.ToArray()),
            SettingsLayout.Card(null, null,
                SettingsLayout.Block(SettingsLayout.Buttons(
                    Button("Show Sync Code…", () => { if (E.SyncCode is string c) ShowSyncCode(c); }),
                    Button("Turn Off Sync…", () =>
                    {
                        if (Confirm("Turn Off Sync?", "This PC leaves the sync chain. Your snippets stay on this PC and on your other devices.", "Turn Off"))
                            Run(E.TurnOff);
                    }, danger: true)), 16, 8)));
    }

    // ---------------- Actions ----------------

    async void Run(Func<Task> work)
    {
        _busy = true;
        Rebuild();
        try { await work(); }
        catch (Exception e) { MacAlert.Show("Sync failed", e.Message, new[] { "OK" }); }
        finally { _busy = false; Rebuild(); }
    }

    static bool Confirm(string title, string message, string action) =>
        MacAlert.Show(title, message, new[] { action, "Cancel" }).Result == 0;

    public static void ShowSyncCode(string code)
    {
        var words = code.Split(' ');
        var grid = new UniformGrid4();
        for (int i = 0; i < words.Length; i++)
        {
            var cell = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 2, 0, 2) };
            var num = Mac.Text($"{i + 1}.", 12, Theme.TextSecondary);
            num.Width = 22;
            cell.Children.Add(num);
            var w = Mac.Text(words[i], 13, Theme.TextPrimary);
            w.FontFamily = new FontFamily("Cascadia Mono, Consolas");
            cell.Children.Add(w);
            grid.Children.Add(cell);
        }
        var box = new Border { Child = grid, Padding = new Thickness(14), CornerRadius = new CornerRadius(Theme.InRadius), Background = Theme.Surface2 };
        var alert = new MacAlert("Sync Code",
            "These 24 words open your synced data. Write them down and keep them safe: anyone who has them can read your snippets. You need them if you lose all your devices.",
            new[] { "Copy", "Done" }, false, extra: box);
        alert.ShowDialog();
        if (alert.Result == 0) CopyConcealed(code);
    }

    /// <summary>Copies text marked so that clipboard managers and Windows clipboard history skip it.</summary>
    static void CopyConcealed(string text)
    {
        var data = new DataObject();
        data.SetText(text);
        data.SetData("ExcludeClipboardContentFromMonitorProcessing", new System.IO.MemoryStream([0]));
        data.SetData("CanIncludeInClipboardHistory", new System.IO.MemoryStream([0, 0, 0, 0]));
        data.SetData("CanUploadToCloudClipboard", new System.IO.MemoryStream([0, 0, 0, 0]));
        try { Clipboard.SetDataObject(data, true); } catch (System.Runtime.InteropServices.ExternalException) { }
    }

    void JoinWithWords(string server)
    {
        var field = new MacTextField("", "Enter the 24 words", MacAlert.BodyWidth - 48, multiline: true, monospace: true);
        var alert = new MacAlert("Join with the Sync Code", "Enter the 24 words shown on your other device.", new[] { "Join", "Cancel" }, false, extra: field);
        alert.Loaded += (_, _) => field.FocusField();
        alert.ShowDialog();
        if (alert.Result == 0 && field.Text.Trim().Length > 0) Run(() => E.Join(server, field.Text));
    }

    void JoinWithCode(string server)
    {
        var field = new MacTextField("", "XXXX-XXXX-XXXX", 220, monospace: true);
        var alert = new MacAlert("Join with a Pairing Code", "Enter the code shown on your other device.", new[] { "Join", "Cancel" }, false, extra: field);
        alert.Loaded += (_, _) => field.FocusField();
        alert.ShowDialog();
        if (alert.Result != 0) return;
        var code = field.Text;
        Run(async () =>
        {
            var pending = await E.JoinWithCode(server, code);
            using var cts = new CancellationTokenSource();
            var number = $"{pending.Number:D4}";
            var wait = new MacAlert("Waiting for the other device…", $"Check that your other device shows the number {number}, then allow this PC there.",
                new[] { "Cancel" }, false, extra: BigText(number, 40));
            Exception? error = null;
            wait.Loaded += async (_, _) =>
            {
                try { await E.WaitForApproval(pending, cts.Token); wait.Finish(0); }
                catch (OperationCanceledException) { }
                catch (Exception e) { error = e; wait.Finish(1); }
            };
            wait.ShowDialog();
            cts.Cancel();
            if (error != null) throw error;
        });
    }

    void AddDevice()
    {
        Run(async () =>
        {
            var req = await E.OpenPairing();
            using var cts = new CancellationTokenSource();
            SyncEngine.PairingJoin? joined = null;
            Exception? error = null;
            var show = new MacAlert("Add a Device",
                "On the new device, choose Join with a Pairing Code and enter this code. It works for 5 minutes.",
                new[] { "Cancel" }, false, extra: BigText(req.Code, 32));
            show.Loaded += async (_, _) =>
            {
                try { joined = await E.WaitForJoin(req, cts.Token); show.Finish(0); }
                catch (OperationCanceledException) { }
                catch (Exception e) { error = e; show.Finish(1); }
            };
            show.ShowDialog();
            cts.Cancel();
            if (error != null) throw error;
            if (joined == null) { await E.ClosePairing(req.Pairing.Slot); return; }
            var number = $"{joined.Number:D4}";
            var allow = MacAlert.Show($"Allow “{joined.Name}” to sync?", $"Check that the other device shows the number {number}.", new[] { "Allow", "Deny" }).Result == 0;
            if (allow) await E.Allow(joined);
            else await E.ClosePairing(joined.Slot);
        });
    }

    void RemoveDevice(SyncEngine.DeviceRow d)
    {
        if (Confirm($"Remove “{d.Name}”?", "The device stops syncing at once. Your other devices move to a new sync code, which Kauri Clip will show you.", "Remove"))
            Run(() => E.RemoveDevice(d.Id));
    }

    static FrameworkElement BigText(string text, double size)
    {
        var t = new TextBlock
        {
            Text = text,
            FontFamily = new FontFamily("Cascadia Mono, Consolas"),
            FontSize = size,
            FontWeight = FontWeights.SemiBold,
            Foreground = Theme.TextPrimary,
            HorizontalAlignment = HorizontalAlignment.Center,
        };
        return t;
    }

    /// <summary>Four equal columns.</summary>
    sealed class UniformGrid4 : System.Windows.Controls.Primitives.UniformGrid
    {
        public UniformGrid4() => Columns = 4;
    }
}
