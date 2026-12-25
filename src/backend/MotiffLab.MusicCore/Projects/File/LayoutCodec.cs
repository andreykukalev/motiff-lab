using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>
/// "layout" of a Notes since version 27 (decision record 0047; docs/project-file.md, "The lines and pages"): {"choice",
/// "barsInLine" (with the choice "bars"), "spacing", "linesUnread" (true), "kept": [{"for", "from", "lines", "pages" (left out
/// until they are told), "size": {"staff", "line"}}]}; left out while nothing is written down for the notes.
/// </summary>
internal static class LayoutCodec
{
    internal const string Field = "layout";

    internal static void WriteLayout(Utf8JsonWriter json, PieceLayout? layout)
    {
        if (layout is null)
        {
            return;
        }

        json.WriteStartObject(Field);
        json.WriteString("choice", JsonWrite.Name(layout.Choice));
        if (layout.BarsInLine is { } bars)
        {
            json.WriteNumber("barsInLine", bars);
        }

        if (layout.Spacing is { } spacing)
        {
            json.WriteString("spacing", JsonWrite.Name(spacing));
        }

        if (layout.Unread)
        {
            json.WriteBoolean("linesUnread", true);
        }

        json.WriteStartArray("kept");
        foreach (KeptLines kept in layout.Kept)
        {
            WriteKept(json, kept);
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void WriteKept(Utf8JsonWriter json, KeptLines kept)
    {
        json.WriteStartObject();
        json.WriteString("for", JsonWrite.Name(kept.For));
        if (kept.From is { } from)
        {
            json.WriteString("from", JsonWrite.Name(from));
        }

        JsonWrite.Numbers(json, "lines", kept.Lines.Lines.Select(static start => start.Value));
        if (kept.Lines.Pages.Count > 0)
        {
            JsonWrite.Numbers(json, "pages", kept.Lines.Pages.Select(static start => start.Value));
        }

        if (kept.Size is { } size)
        {
            json.WriteStartObject("size");
            json.WriteNumber("staff", size.Staff);
            json.WriteNumber("line", size.Line);
            json.WriteEndObject();
        }

        json.WriteEndObject();
    }

    /// <summary>The layout a Notes entry keeps; null when it has none, as in every file before 27.</summary>
    /// <param name="entry">The Notes entry.</param>
    /// <param name="later">
    /// Whether a later version wrote the file: a layout this build cannot read is then none here, its field written back as it came.
    /// </param>
    internal static PieceLayout? ReadLayout(JsonElement entry, bool later)
    {
        if (!entry.TryGetProperty(Field, out JsonElement layout))
        {
            return null;
        }

        try
        {
            return Read(Expected(layout, Field));
        }
        catch (ProjectFileException) when (later)
        {
            return null;
        }
    }

    private static PieceLayout Read(JsonElement layout)
    {
        LineChoice choice = LowerName<LineChoice>(layout, "choice");
        int? bars = layout.TryGetProperty("barsInLine", out _) ? Integer(layout, "barsInLine") : null;
        KeptLines[] kept = [.. Elements(Property(layout, "kept", JsonValueKind.Array), "kept").Select(ReadKept)];
        bool counted = choice == LineChoice.Bars ? bars is >= 1 and <= PieceLayout.MaxBarsInLine : bars is null && kept.All(static each => each.For != LineChoice.Bars);
        if (!counted || kept.DistinctBy(static each => each.For).Count() != kept.Length)
        {
            throw Damaged(Field);
        }

        return new PieceLayout
        {
            Choice = choice,
            BarsInLine = bars,
            Spacing = layout.TryGetProperty("spacing", out _) ? LowerName<BarSpacing>(layout, "spacing") : null,
            Unread = layout.TryGetProperty("linesUnread", out _) && Boolean(layout, "linesUnread"),
            Kept = kept,
        };
    }

    private static KeptLines ReadKept(JsonElement kept)
    {
        Expect(kept, JsonValueKind.Object, "kept");
        ScoreLines lines;
        try
        {
            lines = new ScoreLines(Starts(kept, "lines"), kept.TryGetProperty("pages", out _) ? Starts(kept, "pages") : []);
        }
        catch (ArgumentException)
        {
            throw Damaged("lines");
        }

        return new KeptLines(LowerName<LineChoice>(kept, "for"), lines)
        {
            From = kept.TryGetProperty("from", out _) ? LowerName<LineSource>(kept, "from") : null,
            Size = kept.TryGetProperty("size", out JsonElement size) ? NoteSize.Of(Number(Expected(size, "size"), "staff"), Number(size, "line")) ?? throw Damaged("size") : null,
        };
    }

    private static Tick[] Starts(JsonElement kept, string name) =>
        [.. Elements(Property(kept, name, JsonValueKind.Array), name).Select(start => start.ValueKind == JsonValueKind.Number && start.TryGetInt64(out long value) && value >= 0 ? new Tick(value) : throw Damaged(name))];
}
