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
/// numbers are a ratchet: a change may make them better, never worse.
/// </summary>
public class RecordingMeasureTests
{
    private const string Ratchet = "recording-measures.txt";

    /// <summary>The cases: the engine's MIDI and the truth, the print (a fixture already in the tests) and its metre.</summary>
    private static readonly (string Name, string[] Print)[] s_cases =
    [
        ("fur-elise", ["Import", "MusicXml", "Fixtures", "FurElise.musicxml"]),
        ("promenade", ["Import", "Scan", "Fixtures", "copisteria-promenade-page-1.musicxml"]),
    ];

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

    /// <summary>The ways of writing the notes heard that are measured, by name; A0 and A1 in <paramref name="signature"/> when a grid can have it.</summary>
    internal static IEnumerable<(string Variant, ImportedPiece Written)> Variants(ImportedPiece heard, RecordingTruth truth, ImportedPiece print, TimeSignature signature)
    {
        yield return ("now", RecordingVariants.Now(heard));
        yield return ("now-notes-hint", RecordingVariants.Hinted(heard, RecordingVariants.NotesHint(print)));
        if (BarGrid.Signatures.Contains(signature))
        {
            yield return ("a0-player-hint", RecordingVariants.Hinted(heard, RecordingVariants.PlayerHint(truth, signature)));
        }

        if (RecordingVariants.PrintGrid(heard, truth, signature) is { } printGrid)
        {
            yield return ("a1-print-grid", printGrid);
        }
    }

    [Fact]
    public void The_reference_recordings_are_written_no_worse_than_recorded()
    {
        string written = string.Join('\n', Measured().Select(measures => measures.Line())) + "\n";
        Dictionary<string, string> kept = Lines(File.ReadAllText(FixturePath("Import", "Transcription", "Golden", Ratchet)));
        bool update = Environment.GetEnvironmentVariable("MOTIFF_UPDATE_SNAPSHOTS") == "1";
        foreach ((string key, string now) in Lines(written))
        {
            // Writing the numbers again takes a new way of writing, or better numbers; never worse ones.
            Assert.True(kept.ContainsKey(key) || update, $"{key} has no recorded numbers: write them with MOTIFF_UPDATE_SNAPSHOTS=1.");
            string[] worse = kept.TryGetValue(key, out string? before) ? [.. Worse(before, now)] : [];
            Assert.True(worse.Length == 0, $"{key} got worse: {string.Join(", ", worse)}");
        }

        if (update)
        {
            TextGoldens.AssertTextGolden(Path.Combine("Import", "Transcription"), Ratchet, written);
        }
    }

    [Fact]
    public void Writing_the_notes_heard_changes_no_pitch_adds_no_note_and_keeps_every_deviation_as_played()
    {
        foreach (RecordingMeasures measures in Measured())
        {
            Assert.Equal((0, 0, 0), (measures.ChangedPitches, measures.AddedNotes, measures.LostNotes));
            Assert.True(measures.Deviations.Heard > 0, $"{measures.Case}: the engine heard none of the deviations.");
        }
    }

    [Fact]
    public void The_print_grid_puts_the_downbeats_on_bar_lines_and_keeps_the_tempo()
    {
        // The measures themselves: bars laid from the truth must score as the truth.
        RecordingMeasures grid = Measured().Single(measures => measures is { Case: "fur-elise", Variant: "a1-print-grid" });

        Assert.True(grid.Downbeats.On * 100 >= grid.Downbeats.Of * 98, grid.Line());
        Assert.Equal((grid.TruthBars, grid.Pickup.Played), (grid.WrittenBars, grid.Pickup.Written));
        Assert.InRange(grid.TempoRatio, 0.97, 1.03);
        Assert.False(grid.TempoDoubled);
    }

    /// <summary>The ratchet's lines by case and variant: "case variant" to the measures.</summary>
    private static Dictionary<string, string> Lines(string text) => text.Split('\n', StringSplitOptions.RemoveEmptyEntries)
        .ToDictionary(line => line[..line.IndexOf(':', StringComparison.Ordinal)], line => line[(line.IndexOf(':', StringComparison.Ordinal) + 1)..]);

    /// <summary>The measures of <paramref name="now"/> worse than <paramref name="kept"/>.</summary>
    private static IEnumerable<string> Worse(string kept, string now)
    {
        Dictionary<string, string> before = Pairs(kept), after = Pairs(now);
        foreach ((string name, string value) in after)
        {
            if (!before.TryGetValue(name, out string? old) || Badness(name, value) > Badness(name, old) + 1e-9)
            {
                yield return $"{name} {old} -> {value}";
            }
        }
    }

    private static Dictionary<string, string> Pairs(string measures) => measures.Split(' ', StringSplitOptions.RemoveEmptyEntries)
        .Select(pair => pair.Split('=')).ToDictionary(pair => pair[0], pair => pair[1]);

    /// <summary>How bad a measure is, lower better: a share found counts down, a count against the truth by its distance, a tempo by its octaves off.</summary>
    private static double Badness(string name, string value)
    {
        double[] parts = [.. value.Split('/').Select(part => double.Parse(part, CultureInfo.InvariantCulture))];
        return name switch
        {
            "downbeats" or "inBar" or "onBeat" or "kept" => (parts[1] * 1000) - parts[0],
            "bars" or "pickup" => Math.Abs(parts[0] - parts[1]),
            "tempo" => Math.Abs(Math.Log2(parts[0])),
            _ => parts[0],
        };
    }
}