using System.Text.Json.Nodes;
using Kauri.Core;

namespace Kauri.Sync;

/// <summary>The settings that sync between devices (docs/sync.md §4.2, kind <c>settings</c>).</summary>
public static class SyncSettings
{
    /// <summary>The one settings record of a chain has this local ID.</summary>
    public const string LocalId = "settings";

    /// <summary>The sync.json switch for clipboard history, synced like a setting.</summary>
    public const string HistoryField = "syncsHistory";

    public sealed record Entry(string Field, Func<AppSettings, JsonNode> Get, Action<AppSettings, JsonNode> Set, JsonNode Default);

    static Entry Int(string field, Func<AppSettings, int> get, Action<AppSettings, int> set, int def) =>
        new(field, s => JsonValue.Create(get(s)), (s, v) => { if (AsInt(v) is int i) set(s, i); }, JsonValue.Create(def));

    static Entry Flag(string field, Func<AppSettings, bool> get, Action<AppSettings, bool> set, bool def) =>
        new(field, s => JsonValue.Create(get(s)), (s, v) => { if (v is JsonValue j && j.TryGetValue(out bool b)) set(s, b); }, JsonValue.Create(def));

    static int? AsInt(JsonNode v) =>
        v is JsonValue j && j.TryGetValue(out long l) && l >= 0 && l <= int.MaxValue ? (int)l : null;

    /// <summary>Field names are shared with the macOS client. Shortcuts, excluded
    /// apps and other per-device settings never sync.</summary>
    public static readonly Entry[] Entries =
    [
        Int("maximumHistoryCount", s => s.MaximumHistoryCount, (s, v) => s.MaximumHistoryCount = v, 30),
        Int("inlineMenuItemLimit", s => s.InlineMenuItemLimit, (s, v) => s.InlineMenuItemLimit = v, 0),
        Int("folderMenuItemLimit", s => s.FolderMenuItemLimit, (s, v) => s.FolderMenuItemLimit = v, 10),
        Int("maximumMenuItemTitleLength", s => s.MaximumMenuItemTitleLength, (s, v) => s.MaximumMenuItemTitleLength = v, 20),
        Flag("marksMenuItemsWithNumbers", s => s.MarksMenuItemsWithNumbers, (s, v) => s.MarksMenuItemsWithNumbers = v, true),
        Flag("startsMenuItemTitlesAtZero", s => s.StartsMenuItemTitlesAtZero, (s, v) => s.StartsMenuItemTitlesAtZero = v, false),
        Flag("addsNumericKeyEquivalents", s => s.AddsNumericKeyEquivalents, (s, v) => s.AddsNumericKeyEquivalents = v, false),
        Flag("showsSnippetsAboveHistory", s => s.ShowsSnippetsAboveHistory, (s, v) => s.ShowsSnippetsAboveHistory = v, false),
        Flag("showsIconsInMenu", s => s.ShowsIconsInMenu, (s, v) => s.ShowsIconsInMenu = v, true),
        Flag("showsToolTipsOnMenuItems", s => s.ShowsToolTipsOnMenuItems, (s, v) => s.ShowsToolTipsOnMenuItems = v, true),
        Int("maximumToolTipLength", s => s.MaximumToolTipLength, (s, v) => s.MaximumToolTipLength = v, 200),
        Flag("showsImagesInMenu", s => s.ShowsImagesInMenu, (s, v) => s.ShowsImagesInMenu = v, true),
        Int("thumbnailWidth", s => s.ThumbnailWidth, (s, v) => s.ThumbnailWidth = v, 100),
        Int("thumbnailHeight", s => s.ThumbnailHeight, (s, v) => s.ThumbnailHeight = v, 32),
        Flag("showsColorPreviewInMenu", s => s.ShowsColorPreviewInMenu, (s, v) => s.ShowsColorPreviewInMenu = v, true),
        Flag("showsClearHistoryMenuItem", s => s.ShowsClearHistoryMenuItem, (s, v) => s.ShowsClearHistoryMenuItem = v, true),
        Flag("showsClearHistoryAlert", s => s.ShowsClearHistoryAlert, (s, v) => s.ShowsClearHistoryAlert = v, true),
        Flag("reordersClipsAfterPasting", s => s.ReordersClipsAfterPasting, (s, v) => s.ReordersClipsAfterPasting = v, true),
        Flag("allowsDuplicateHistory", s => s.AllowsDuplicateHistory, (s, v) => s.AllowsDuplicateHistory = v, true),
        Flag("overwritesDuplicateHistory", s => s.OverwritesDuplicateHistory, (s, v) => s.OverwritesDuplicateHistory = v, true),
    ];

    /// <summary>The value to record for a local setting, or null if the record already
    /// has it. A default value never overrides a field that is not there yet,
    /// so a device that joins with untouched settings takes the others'.</summary>
    public static JsonNode? Change(JsonNode local, JsonNode? recorded, JsonNode def)
    {
        if (recorded != null) return recorded.ToJsonString() == local.ToJsonString() ? null : local;
        return local.ToJsonString() == def.ToJsonString() ? null : local;
    }
}
