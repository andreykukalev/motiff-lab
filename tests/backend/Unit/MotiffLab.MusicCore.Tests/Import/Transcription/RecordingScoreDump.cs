using System.Globalization;
using System.Text;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>
/// The score as music-core imports it, for <c>Fixtures/make_case.py</c>, which plays it as a reference recording: run by
/// hand with MOTIFF_SCORE_DUMP set to "score.musicxml=dump.json". Bars as [number, onset, end, numerator, denominator],
/// notes as [pitch, onset, length, velocity, track], in canonical ticks.
/// </summary>
public class RecordingScoreDump
{
    [ByHandFact("MOTIFF_SCORE_DUMP")]
    public void The_score_is_written_for_the_case_script()
    {
        string[] paths = Environment.GetEnvironmentVariable("MOTIFF_SCORE_DUMP")!.Split('=');
        ImportedPiece piece = PieceImporter.Import(Path.GetFileName(paths[0]), File.ReadAllBytes(paths[0])).Piece!;
        var text = new StringBuilder("{\"bars\":[");
        text.AppendJoin(",", piece.Meter.BarsBefore(piece.End).Select(bar => string.Create(CultureInfo.InvariantCulture,
            $"[{bar.Number},{bar.Span.Onset.Value},{bar.Span.End.Value},{bar.Signature.Numerator},{bar.Signature.Denominator}]")));
        text.Append("],\"notes\":[");
        text.AppendJoin(",", piece.Notes.OrderBy(note => note.Span.Onset.Value).ThenBy(note => note.Pitch.MidiNumber).Select(note => string.Create(CultureInfo.InvariantCulture,
            $"[{note.Pitch.MidiNumber},{note.Span.Onset.Value},{note.Span.Duration},{note.Velocity},{note.Track}]")));
        File.WriteAllText(paths[1], text.Append("]}").ToString());
    }
}