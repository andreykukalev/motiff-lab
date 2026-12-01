using System.Globalization;
using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>
/// The measures on Andrei's own recordings (v1.8 з-1), run by hand, never in CI: his files are copyrighted and stay in the
/// project folder. Set MOTIFF_PROJECT_FILES to that folder and MOTIFF_RECORDING_MEASURE_OUT to the Markdown file to
/// write; without them the test is skipped. Per piece: the engine's MIDI from his project file, the truth from the
/// November bar map, the print read from his vector PDF by the app's reader.
/// </summary>
public class RealRecordingMeasures
{
    private static readonly (string Name, string Project, string Bars, string Pdf)[] s_pieces =
    [
        ("santiago", "v12-einaudi-santiago.motiff.json", "santiago-bars.json", "Santiago.pdf"),
        ("all-my-joy", "v12-paterlini-all-my-joy.motiff.json", "all-my-joy-bars.json", "All My Joy All My Pain.pdf"),
    ];

    [ByHandFact("MOTIFF_PROJECT_FILES", "MOTIFF_RECORDING_MEASURE_OUT")]
    public void Andreis_recordings_are_measured_when_asked()
    {
        string root = Environment.GetEnvironmentVariable("MOTIFF_PROJECT_FILES")!, output = Environment.GetEnvironmentVariable("MOTIFF_RECORDING_MEASURE_OUT")!;

        var text = new StringBuilder();
        foreach ((string name, string project, string bars, string pdf) in s_pieces)
        {
            using JsonDocument file = JsonDocument.Parse(File.ReadAllBytes(Path.Combine(root, "councils", "project-continuity", "golden-inputs", project)));
            ImportedPiece heard = PieceImporter.Import("heard.mid", Convert.FromBase64String(file.RootElement.GetProperty("source").GetString()!)).Piece!;
            string map = File.ReadAllText(Path.Combine(root, "merge-prototype", bars));
            RecordingTruth truth = RecordingTruth.FromBarMap(name, map);
            ImportedPiece print = Read(File.ReadAllBytes(Path.Combine(root, "product", "research", "recording-notes-2026-12-01", "pdf", pdf)));
            text.Append(CultureInfo.InvariantCulture, $"\n### {name}\n\n{Compared(map, print)}\n\n");
            text.Append("| variant | bars written / print | pickup ♩ | downbeats on bar lines | tempo ×written | notes in bar / on beat | chords | rests | tied | tuplets | 32nds | a bar: chords / rests / tied / tuplets / 32nds | changed / added / lost |\n");
            text.Append("|---|---|---|---|---|---|---|---|---|---|---|---|---|\n");
            foreach ((string variant, ImportedPiece written) in RecordingMeasureTests.Variants(heard, truth, print, TimeSignature.CommonTime))
            {
                text.Append(Row(RecordingMeasure.Of(variant, truth, heard, written, print)));
            }

            NotationCounts printed = NotationCounts.Of(RecordingMeasure.Printing(print));
            text.Append(CultureInfo.InvariantCulture, $"| print (vector reader) | {printed.Bars} | | | | | {printed.Chords} | {printed.Rests} | {printed.Tied} | {printed.Tuplets} | {printed.ThirtySeconds} | {printed.PerBar()} | |\n");
        }

        File.WriteAllText(output, text.ToString());
    }

    /// <summary>The print as the app reads a vector PDF into Notes: its pages read and joined.</summary>
    private static ImportedPiece Read(byte[] pdf) =>
        PieceImporter.Import("scan.musicxml", ScanJoin.Join([.. VectorReader.Read(pdf).Where(page => page.MusicXml is not null).Select(page => page.MusicXml!)])).Piece!;

    private static string Row(RecordingMeasures m) => string.Create(CultureInfo.InvariantCulture,
        $"| {m.Variant} | {m.WrittenBars} / {m.TruthBars} | {m.Pickup.Written:0.##} / {m.Pickup.Played:0.##} | {m.Downbeats.On} of {m.Downbeats.Of} | {m.TempoRatio:0.00}{(m.TempoDoubled ? " (×2 error)" : "")} | "
        + $"{m.Notes.InBar} / {m.Notes.OnBeat} of {m.Notes.Of} | {m.Written.Chords} | {m.Written.Rests} | {m.Written.Tied} | {m.Written.Tuplets} | {m.Written.ThirtySeconds} | {m.Written.PerBar()} | {m.ChangedPitches} / {m.AddedNotes} / {m.LostNotes} |\n");

    /// <summary>Where the bar map's bars (their lengths in quarters) and the Notes' bars differ.</summary>
    private static string Compared(string map, ImportedPiece print)
    {
        using JsonDocument document = JsonDocument.Parse(map);
        double[] mapped = [.. document.RootElement.EnumerateArray().Select(bar => bar.GetProperty("length").GetDouble())];
        double[] read = [.. print.Meter.BarsBefore(print.End).Select(bar => bar.Span.Duration / 480.0)];
        string[] metres = [.. print.Meter.BarsBefore(print.End).Select(bar => bar.Signature.ToString()).Distinct()];
        int[] differ = [.. Enumerable.Range(0, Math.Min(mapped.Length, read.Length)).Where(i => Math.Abs(mapped[i] - read[i]) > 1e-6)];
        return string.Create(CultureInfo.InvariantCulture,
            $"Bar map: {mapped.Length} bars ({(mapped[0] < mapped[^1] ? "pickup of " + mapped[0] + " ♩ + " + (mapped.Length - 1) : "no pickup")}). Notes from the PDF: {read.Length} bars, pickup {print.Meter.HasPickup}, metres {string.Join(", ", metres)}, "
            + $"{print.Notes.Count} notes. Bars of another length (by index from 0): {(differ.Length == 0 ? "none" : string.Join(", ", differ.Select(i => $"{i} ({read[i]:0.##} ♩ vs {mapped[i]:0.##})")))}.");
    }
}