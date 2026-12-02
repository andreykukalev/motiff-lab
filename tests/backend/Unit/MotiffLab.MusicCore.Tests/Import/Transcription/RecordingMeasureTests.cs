using System.Globalization;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Tests.Golden;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>
/// The reference recordings (v1.8 з-1, <c>Fixtures/README.md</c>): public-domain pieces played with rubato, a tempo change
/// and deliberate deviations, heard by Transkun 2.0.1, measured against the exact truth of what was played. Today's
/// numbers are a ratchet, like the quality baseline: worse fails, and better fails too until the numbers are written again,
/// so an improvement is locked in.
/// </summary>
public class RecordingMeasureTests
{
    private const string Ratchet = "recording-measures.txt";

    /// <summary>The cases: the engine's MIDI and the truth, and the print (a fixture in the tests).</summary>
    private static readonly (string Name, string[] Print)[] s_cases =
    [
        ("fur-elise", ["Import", "MusicXml", "Fixtures", "FurElise.musicxml"]),
        ("amazing-grace", ["Import", "Transcription", "Fixtures", "amazing-grace.musicxml"]),
        ("promenade", ["Import", "Scan", "Fixtures", "copisteria-promenade-page-1.musicxml"]),
    ];

    /// <summary>Measures shown for reading only, not ratcheted: the print's own counts.</summary>
    private static readonly string[] s_unranked = ["print"];

    private static string FixturePath(params string[] parts) => Path.Combine([AppContext.BaseDirectory, .. parts]);

    private static IEnumerable<RecordingMeasures> Measured()
    {
        foreach ((string name, string[] printPath) in s_cases)
        {
            string engine = FixturePath("Import", "Transcription", "Fixtures", $"transkun-{name}-played.mid");
            ImportedPiece heard = PieceImporter.Import(Path.GetFileName(engine), File.ReadAllBytes(engine)).Piece!;
            RecordingTruth truth = RecordingTruth.Read(File.ReadAllText(Path.ChangeExtension(engine, ".truth.json")));
            ImportedPiece print = PieceImporter.Import(printPath[^1], File.ReadAllBytes(FixturePath(printPath))).Piece!;
            foreach ((string variant, ImportedPiece written) in Variants(heard, truth, print, Metre(print)))
            {
                yield return RecordingMeasure.Of(variant, truth, heard, written, print);
            }
        }
    }

    /// <summary>The metre of the print's first whole bar.</summary>
    internal static TimeSignature Metre(ImportedPiece print) =>
        print.Meter.BarAt(new Tick(print.Meter.HasPickup ? print.Meter.BarAt(Tick.Zero).Span.End.Value : 0)).Signature;

    /// <summary>
    /// The ways of writing the notes heard that are measured, by name; A0 and the truth grid in <paramref name="signature"/>
    /// when a grid can have it. "a1-truth-grid" is A1's upper bound, laid from the exact beat map; "a1" is з-3's frame from
    /// the Notes, "a2" з-4's with the rhythm of their bars, "a0-player" the player's metre, tempo and pickup.
    /// </summary>
    internal static IEnumerable<(string Variant, ImportedPiece Written)> Variants(ImportedPiece heard, RecordingTruth truth, ImportedPiece print, TimeSignature signature)
    {
        yield return ("now", RecordingVariants.Now(heard));
        yield return ("now-notes-hint", RecordingVariants.Hinted(heard, RecordingVariants.NotesHint(print)));
        if (BarGrid.Signatures.Contains(signature))
        {
            yield return ("a0-player-hint", RecordingVariants.Hinted(heard, RecordingVariants.PlayerHint(truth, signature)));
            yield return ("a0-player", RecordingVariants.Player(heard, truth, signature));
        }

        yield return ("a1", RecordingVariants.Frame(heard, print));
        yield return ("a2", RecordingVariants.Rhythm(heard, print));

        if (RecordingVariants.TruthGrid(heard, truth, signature) is { } truthGrid)
        {
            yield return ("a1-truth-grid", truthGrid);
        }
    }

    [Fact]
    public void The_reference_recordings_are_written_as_recorded_in_the_ratchet()
    {
        string written = string.Join('\n', Measured().Select(measures => measures.Line())) + "\n";
        Dictionary<string, string> kept = Lines(File.ReadAllText(FixturePath("Import", "Transcription", "Golden", Ratchet)));
        Dictionary<string, string> now = Lines(written);
        bool update = Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1";

        // A line no longer measured would drop out of the ratchet unseen: it fails, even when the numbers are written again.
        string[] dropped = [.. kept.Keys.Except(now.Keys)];
        Assert.True(dropped.Length == 0, $"No longer measured: {string.Join(", ", dropped)}.");
        foreach ((string key, string measures) in now)
        {
            Assert.True(kept.ContainsKey(key) || update, $"{key} has no recorded numbers: write them with MOTIFF_UPDATE_SNAPSHOTS=1.");
            if (!kept.TryGetValue(key, out string? before))
            {
                continue;
            }

            (string[] worse, string[] better) = Compared(before, measures);
            Assert.True(worse.Length == 0, $"{key} got worse: {string.Join(", ", worse)}.");
            Assert.True(better.Length == 0 || update, $"{key} got better: {string.Join(", ", better)}. Update the golden (MOTIFF_UPDATE_SNAPSHOTS=1) to lock it in.");
        }

        if (update)
        {
            TextGoldens.AssertTextGolden(Path.Combine("Import", "Transcription"), Ratchet, written);
        }
    }

    [Fact]
    public void Writing_the_notes_heard_changes_no_pitch_adds_or_loses_no_note_and_hears_the_deviations()
    {
        // Every deviation written as played (100 %) on the frame from the Notes (decision record 0037); the other ways of
        // writing keep today's share in the ratchet.
        foreach (RecordingMeasures measures in Measured())
        {
            Assert.Equal((0, 0, 0), (measures.ChangedPitches, measures.AddedNotes, measures.LostNotes));
            Assert.True(measures.Deviations.Heard > 0, $"{measures.Case}: the engine heard none of the deviations.");
            Assert.True(measures.Variant is not ("a1" or "a2") || measures.Deviations.Kept == measures.Deviations.Heard, measures.Line());
        }
    }

    [Fact]
    public void The_Notes_rhythm_is_no_worse_than_the_frame_alone_on_any_measure()
    {
        // v1.8 з-4: a2 against a1 on every case, tuplets and 32nds by their distance from the print's.
        Dictionary<string, string> lines = Lines(string.Join('\n', Measured().Select(measures => measures.Line())));
        foreach (string name in s_cases.Select(entry => entry.Name))
        {
            (string[] worse, _) = Compared(lines[$"{name} a1"], lines[$"{name} a2"]);
            Assert.True(worse.Length == 0, $"{name} a2 is worse than a1: {string.Join(", ", worse)}.");
        }
    }

    [Fact]
    public void The_truth_grid_puts_the_downbeats_on_bar_lines_and_keeps_the_tempo()
    {
        // The measures themselves: bars laid from the truth must score as the truth.
        foreach (RecordingMeasures grid in Measured().Where(measures => measures.Variant == "a1-truth-grid"))
        {
            Assert.True(grid.Downbeats.On * 100 >= grid.Downbeats.Of * 98, grid.Line());
            Assert.Equal((grid.TruthBars, grid.Pickup.Played), (grid.WrittenBars, grid.Pickup.Written));
            Assert.InRange(grid.TempoRatio, 0.97, 1.03);
            Assert.False(grid.TempoDoubled);
        }
    }

    /// <summary>The ratchet's lines by case and variant: "case variant" to the measures.</summary>
    private static Dictionary<string, string> Lines(string text) => text.Split('\n', StringSplitOptions.RemoveEmptyEntries)
        .ToDictionary(line => line[..line.IndexOf(':', StringComparison.Ordinal)], line => line[(line.IndexOf(':', StringComparison.Ordinal) + 1)..]);

    /// <summary>The measures of <paramref name="now"/> worse and better than <paramref name="kept"/>; a measure added or gone counts as worse.</summary>
    private static (string[] Worse, string[] Better) Compared(string kept, string now)
    {
        Dictionary<string, string> before = Pairs(kept), after = Pairs(now);
        var worse = new List<string>();
        var better = new List<string>();
        foreach (string name in before.Keys.Union(after.Keys).Except(s_unranked))
        {
            if (!before.TryGetValue(name, out string? old) || !after.TryGetValue(name, out string? value))
            {
                worse.Add($"{name} {old ?? "—"} -> {(after.TryGetValue(name, out string? added) ? added : "—")}");
                continue;
            }

            double change = Badness(name, after) - Badness(name, before);
            if (change > 1e-9)
            {
                worse.Add($"{name} {old} -> {value}");
            }
            else if (change < -1e-9)
            {
                better.Add($"{name} {old} -> {value}");
            }
        }

        return ([.. worse], [.. better]);
    }

    private static Dictionary<string, string> Pairs(string measures) => measures.Split(' ', StringSplitOptions.RemoveEmptyEntries)
        .Select(pair => pair.Split('=')).ToDictionary(pair => pair[0], pair => pair[1]);

    /// <summary>
    /// How bad a measure of a line is, lower better: a share found counts down, a count against the truth by its distance, a
    /// tempo by its octaves off; tuplets and 32nds by their distance from the print's, its count a bar times the bars
    /// written, since the Notes' triplets and 32nds written as the print writes them are no worse (v1.8 з-4); other counts up.
    /// </summary>
    private static double Badness(string name, Dictionary<string, string> measures)
    {
        double[] parts = Parts(measures[name]);
        return name switch
        {
            "downbeats" or "inBar" or "onBeat" or "kept" => (parts[1] * 1000) - parts[0],
            "bars" or "pickup" => Math.Abs(parts[0] - parts[1]),
            "tempo" => Math.Abs(Math.Log2(parts[0])),
            "tuplets" or "32nds" => Math.Abs(parts[0] - (Parts(measures["print"])[name == "tuplets" ? 3 : 4] * Parts(measures["bars"])[0])),
            _ => parts[0],
        };
    }

    private static double[] Parts(string value) => [.. value.Split('/').Select(part => double.Parse(part, CultureInfo.InvariantCulture))];
}