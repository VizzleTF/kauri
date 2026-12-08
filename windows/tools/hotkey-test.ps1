# Usage: hotkey-test.ps1 -Exe dist\Kauri.exe -Target notepad|edge|terminal [-Rounds 5] [-Out result.txt]
# Presses the menu hot key while another app is in front, as a person does, and records for how
# long the menu stays on screen, whether keys reach it, and whether a pick pastes into that app.
# Exits 1 if any check fails.
param(
    [Parameter(Mandatory)] [string] $Exe,
    [string] $Target = "notepad",
    [int] $Rounds = 5,
    [string] $Out = "hotkey-test.txt"
)
$ErrorActionPreference = "Stop"

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class W
{
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] static extern uint MapVirtualKeyW(uint code, uint type);
    /// a key with its scan code, as a keyboard sends it
    static void Key(byte vk, uint flags) { keybd_event(vk, (byte)MapVirtualKeyW(vk, 0), flags, UIntPtr.Zero); }
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int dx, int dy, uint data, UIntPtr extra);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] static extern int GetWindowLongW(IntPtr h, int i);

    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }

    public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }

    /// visible tool windows (the menu) of a process
    public static int MenuCount(uint pid)
    {
        int n = 0;
        EnumWindows((h, l) =>
        {
            if (Pid(h) == pid && IsWindowVisible(h) && (GetWindowLongW(h, -20) & 0x80) != 0) n++;
            return true;
        }, IntPtr.Zero);
        return n;
    }

    /// screen rect of the first visible menu of a process
    public static RECT MenuRect(uint pid)
    {
        RECT found = new RECT();
        EnumWindows((h, l) =>
        {
            if (Pid(h) == pid && IsWindowVisible(h) && (GetWindowLongW(h, -20) & 0x80) != 0) { GetWindowRect(h, out found); return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static IntPtr MainWindow(uint pid)
    {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, l) =>
        {
            RECT r;
            if (Pid(h) == pid && IsWindowVisible(h) && GetWindowRect(h, out r) && r.Right - r.Left > 200) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static void Click(IntPtr h)
    {
        RECT r; GetWindowRect(h, out r);
        SetCursorPos((r.Left + r.Right) / 2, (r.Top + r.Bottom) / 2);
        System.Threading.Thread.Sleep(50);
        mouse_event(0x2, 0, 0, 0, UIntPtr.Zero);
        mouse_event(0x4, 0, 0, 0, UIntPtr.Zero);
    }

    const uint UP = 2;
    /// Ctrl+Shift+V the way a person types it: modifiers first, the key, then the modifiers
    /// let go a little later.
    public static void HotKey(int releaseDelayMs)
    {
        Key(0xA2, 0);
        Key(0xA0, 0);
        System.Threading.Thread.Sleep(30);
        Key(0x56, 0);
        System.Threading.Thread.Sleep(40);
        Key(0x56, UP);
        System.Threading.Thread.Sleep(releaseDelayMs);
        Key(0xA0, UP);
        Key(0xA2, UP);
    }

    public static void Tap(byte vk)
    {
        Key(vk, 0);
        Key(vk, UP);
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string cls, string title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, int msg, IntPtr w, StringBuilder l);

    /// text of Notepad's edit control, or null if it has none we know
    public static string EditText(IntPtr top)
    {
        foreach (var cls in new[] { "Edit", "RichEditD2DPT" })
        {
            IntPtr e = FindWindowExW(top, IntPtr.Zero, cls, null);
            if (e == IntPtr.Zero)
            {
                IntPtr host = FindWindowExW(top, IntPtr.Zero, "NotepadTextBox", null);
                if (host != IntPtr.Zero) e = FindWindowExW(host, IntPtr.Zero, cls, null);
            }
            if (e != IntPtr.Zero)
            {
                var sb = new StringBuilder(4096);
                SendMessageW(e, 0x000D, (IntPtr)sb.Capacity, sb);
                return sb.ToString();
            }
        }
        return null;
    }
}
"@

$log = New-Object System.Collections.Generic.List[string]
$data = Join-Path $(if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { $env:TEMP }) "kauri-hotkey-data"
Remove-Item -Recurse -Force $data -ErrorAction SilentlyContinue
New-Item -ItemType Directory $data | Out-Null
'{"SuppressLoginItemAlert": true}' | Set-Content (Join-Path $data "settings.json")
$trace = Join-Path $data "trace.txt"
$env:KAURI_DATA_DIR = $data
$env:KAURI_TRACE = $trace

$kauri = Start-Process -FilePath $Exe -PassThru
Start-Sleep -Seconds 3
Add-Type -AssemblyName System.Windows.Forms

function Find-Window($proc) {
    foreach ($p in @($proc.Id) + @(Get-Process -Name ($proc.ProcessName) -ErrorAction SilentlyContinue | ForEach-Object Id)) {
        $h = [W]::MainWindow([uint32]$p)
        if ($h -ne [IntPtr]::Zero) { return $h }
    }
    return [IntPtr]::Zero
}

# Copy two clips the way a person does, so Kauri records them.
function Copy-Clips($window) {
    [W]::Click($window)
    Start-Sleep -Milliseconds 400
    foreach ($clip in "first clip", "second clip") {
        foreach ($keys in $clip, "^a", "^c", "{DELETE}") {
            [System.Windows.Forms.SendKeys]::SendWait($keys)
            Start-Sleep -Milliseconds 150
            if ($keys -eq "^c") { $log.Add("copied: '$([W]::EditText($window))'") }
        }
        Start-Sleep -Milliseconds 400
    }
}

if ($Target -eq "terminal") {
    # a terminal has no text field to type the clips into: copy them in Notepad first
    $pad = Start-Process notepad -PassThru
    Start-Sleep -Seconds 3
    Copy-Clips (Find-Window $pad)
    Stop-Process -Id $pad.Id -Force
    $wtDir = Join-Path $data "wt"
    $asset = (Invoke-RestMethod https://api.github.com/repos/microsoft/terminal/releases/latest).assets | Where-Object name -like "*_x64.zip" | Select-Object -First 1
    Invoke-WebRequest $asset.browser_download_url -OutFile "$wtDir.zip"
    Expand-Archive "$wtDir.zip" $wtDir
    $wtExe = (Get-ChildItem $wtDir -Recurse -Filter WindowsTerminal.exe | Select-Object -First 1).FullName
    $log.Add("terminal $($asset.name)")
    # the tab reads one line and saves it, so a paste shows up in a file
    $readLine = Join-Path $data "readline.ps1"
    $pasted = Join-Path $data "pasted.txt"
    'param($Out)', '$line = Read-Host "paste here"', 'Set-Content -Path $Out -Value $line', 'Start-Sleep -Seconds 30' | Set-Content $readLine
}

switch ($Target) {
    "notepad" { $app = Start-Process notepad -PassThru }
    "terminal" { $app = Start-Process $wtExe -ArgumentList "--", "pwsh", "-NoProfile", "-File", $readLine, $pasted -PassThru }
    "edge" {
        $edgeProfile = Join-Path $data "edge"
        $app = Start-Process "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" -ArgumentList "--no-first-run","--no-default-browser-check","--user-data-dir=$edgeProfile","--new-window","about:blank" -PassThru
    }
}
Start-Sleep -Seconds 4
$appWindow = Find-Window $app
if ($appWindow -eq [IntPtr]::Zero) { throw "no window for $Target" }
$appPid = [W]::Pid($appWindow)
$log.Add("target $Target pid $appPid")

if ($Target -ne "terminal") { Copy-Clips $appWindow }

$failed = 0

# The hot-key menu opens under the text caret: its body (inside a 25 px shadow margin at 100 %)
# starts at the caret's left edge, just below it.
function Check-Placement {
    $caret = Get-Content $trace | Where-Object { $_ -match "caret at|no caret" } | Select-Object -Last 1
    $r = [W]::MenuRect([uint32]$kauri.Id)
    if ($caret -match "caret at (-?\d+),(-?\d+)-(-?\d+)") {
        $dx = $r.Left + 25 - [int]$Matches[1]; $dy = $r.Top + 25 - [int]$Matches[3]
        if ([math]::Abs($dx) -le 3 -and [math]::Abs($dy) -le 3) { $log.Add("placement: PASS ($caret, menu at $($r.Left),$($r.Top))") }
        else { $script:failed++; $log.Add("placement: FAIL ($caret, menu at $($r.Left),$($r.Top))") }
    }
    else { $script:failed++; $log.Add("placement: FAIL, $(if ($caret) { $caret } else { 'nothing traced' })") }
}
foreach ($r in 1..$Rounds) {
    [W]::Click($appWindow)
    Start-Sleep -Milliseconds 500
    $fgPid = [W]::Pid([W]::GetForegroundWindow())
    $release = @(60, 150, 400)[($r - 1) % 3]
    [W]::HotKey($release)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $timeline = New-Object System.Collections.Generic.List[string]
    $last = ""; $appeared = $false; $flashed = $false
    while ($sw.ElapsedMilliseconds -lt 2000) {
        $n = [W]::MenuCount([uint32]$kauri.Id)
        if ($n -gt 0) { $appeared = $true } elseif ($appeared) { $flashed = $true }
        $fg = [W]::Pid([W]::GetForegroundWindow())
        $front = if ($fg -eq $kauri.Id) { "kauri" } elseif ($fg -eq $appPid) { "target" } else { "$fg" }
        $state = "menus=$n foreground=$front"
        if ($state -ne $last) { $timeline.Add("$($sw.ElapsedMilliseconds)ms $state"); $last = $state }
        Start-Sleep -Milliseconds 10
    }
    $open = [W]::MenuCount([uint32]$kauri.Id) -gt 0
    [W]::Tap(0x1B) # Escape
    Start-Sleep -Milliseconds 400
    $closedByEscape = [W]::MenuCount([uint32]$kauri.Id) -eq 0
    $ok = $open -and -not $flashed -and $closedByEscape
    if (-not $ok) { $failed++ }
    $log.Add("round $r (modifiers released after $release ms, foreground before: $(if ($fgPid -eq $appPid) {'target'} else {$fgPid})): open=$open flashed=$flashed closedByEscape=$closedByEscape $(if ($ok) {'PASS'} else {'FAIL'})")
    $timeline | ForEach-Object { $log.Add("    $_") }
    if (-not $closedByEscape) { [W]::Click($appWindow); Start-Sleep -Milliseconds 400 }
}

# A pick pastes into the app that was in front. History sits in a "1 - 2" submenu by default:
# Right opens it on the newest clip, Down moves to the older one, Enter pastes it.
if ($Target -eq "notepad") {
    [W]::Click($appWindow)
    Start-Sleep -Milliseconds 400
    [W]::HotKey(100)
    Start-Sleep -Milliseconds 800
    Check-Placement
    [W]::Tap(0x27) # Right
    Start-Sleep -Milliseconds 150
    [W]::Tap(0x28) # Down
    Start-Sleep -Milliseconds 150
    [W]::Tap(0x0D) # Enter
    Start-Sleep -Milliseconds 1000
    $text = [W]::EditText($appWindow)
    if ($null -eq $text) { $failed++; $log.Add("paste: FAIL, Notepad's text control not found") }
    elseif ($text -like "*first clip*") { $log.Add("paste: PASS ('$text')") }
    else { $failed++; $log.Add("paste: FAIL, Notepad holds '$text'") }

    # Typing searches history and snippets: "zzz" matches nothing and Escape clears the query
    # without closing the menu; "scndx" then Backspace fuzzy-finds "second clip", Enter pastes it.
    [W]::Click($appWindow)
    Start-Sleep -Milliseconds 400
    [W]::HotKey(100)
    Start-Sleep -Milliseconds 800
    foreach ($vk in 0x5A, 0x5A, 0x5A) { [W]::Tap($vk); Start-Sleep -Milliseconds 80 } # z z z
    [W]::Tap(0x1B) # Escape
    Start-Sleep -Milliseconds 300
    if ([W]::MenuCount([uint32]$kauri.Id) -gt 0) { $log.Add("search escape: PASS, the menu stayed open") }
    else { $failed++; $log.Add("search escape: FAIL, Escape closed the menu while searching") }
    foreach ($vk in 0x53, 0x43, 0x4E, 0x44, 0x58, 0x08) { [W]::Tap($vk); Start-Sleep -Milliseconds 80 } # s c n d x Backspace
    Start-Sleep -Milliseconds 200
    [W]::Tap(0x0D) # Enter
    Start-Sleep -Milliseconds 1000
    $text = [W]::EditText($appWindow)
    if ($text -like "*first clipsecond clip*") { $log.Add("search paste: PASS ('$text')") }
    else { $failed++; $log.Add("search paste: FAIL, Notepad holds '$text'") }
}
if ($Target -eq "terminal") {
    [W]::Click($appWindow)
    Start-Sleep -Milliseconds 400
    [W]::HotKey(100)
    Start-Sleep -Milliseconds 800
    Check-Placement
    [W]::Tap(0x27) # Right
    Start-Sleep -Milliseconds 150
    [W]::Tap(0x28) # Down
    Start-Sleep -Milliseconds 150
    [W]::Tap(0x0D) # Enter
    Start-Sleep -Milliseconds 1000
    [W]::Tap(0x0D) # Enter ends Read-Host
    Start-Sleep -Milliseconds 1500
    $text = if (Test-Path $pasted) { (Get-Content $pasted -Raw).Trim() } else { $null }
    if ($text -eq "first clip") { $log.Add("paste: PASS ('$text')") }
    else { $failed++; $log.Add("paste: FAIL, the terminal read '$text'") }
}
$log.Add("$failed failed check(s)")
$log.Add("--- Kauri trace ---")
if (Test-Path $trace) { Get-Content $trace | ForEach-Object { $log.Add($_) } }
Stop-Process -Id $kauri.Id -Force -ErrorAction SilentlyContinue
Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue
$log | Set-Content $Out
$log | Write-Output
if ($failed -gt 0) { exit 1 }
