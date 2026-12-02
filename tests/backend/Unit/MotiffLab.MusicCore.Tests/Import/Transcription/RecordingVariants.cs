using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>
/// The ways of writing a recording's notes that the v1.8 plan measures («Варианты подхода»): what the app does now,
/// without the piece's Notes and with the hint it sends from them; A0, the player's metre and tempo as the hint; and an
/// upper bound for A1, the truth grid: bars and beats laid from the exact beat map of what was played (the prototype's
/// grid), not from the Notes; A0 as the player enters it; A1, з-3's frame from the Notes (decision record 0037); and A2,
/// з-4's: the frame with the Notes' rhythm and hands.
/// </summary>
internal static class RecordingVariants
{
    /// <summary>Now, on a piece without Notes: the bars found as for a live performance.</summary>
    public static ImportedPiece Now(ImportedPiece heard) => RecordingBars.Heard(heard, GridSearch.Live).Piece;

    /// <summary>The piece on the bars found with <paramref name="hint"/>, or as <see cref="Now"/> without one.</summary>
    public static ImportedPiece Hinted(ImportedPiece heard, GridHint? hint) => RecordingBars.Heard(heard, new GridSearch { Hint = hint }).Piece;

    /// <summary>
    /// The hint the iPad sends from the piece's working Notes (<c>SourcesRecognising.hint</c>): the first bar's metre, and
    /// the tempo the Notes state; none when the grid offers no such metre, as the iPad then hears again without one.
    /// </summary>
    public static GridHint? NotesHint(ImportedPiece print)
    {
        TimeSignature signature = print.Meter.BarAt(Tick.Zero).Signature;
        PlaybackTempo tempo = PlaybackScore.FromPiece(print).PieceTempos[0];
        int? stated = tempo.Source is TempoSource.Notated or TempoSource.Inferred ? TempoSources.PerMinute(tempo.MicrosecondsPerQuarter) : null;
        return BarGrid.Signatures.Contains(signature) ? new GridHint(signature, stated) : null;
    }

    /// <summary>A0: the metre of the print and the tempo it was played at, as a player enters them.</summary>
    public static GridHint PlayerHint(RecordingTruth truth, TimeSignature signature)
    {
        long[] quarters = [.. truth.Beats.Select(beat => (long)Math.Round(beat.Length * 1e6 * CanonicalTime.TicksPerQuarter / beat.Unit)).Order()];
        return new GridHint(signature, TempoSources.PerMinute((int)quarters[quarters.Length / 2]));
    }

    /// <summary>
    /// A0 as the player enters it (decision record 0037, case 2): the metre of the print, taken as given, and the tempo it
    /// was played at and its pickup as the hint, which the search follows on every path.
    /// </summary>
    public static ImportedPiece Player(ImportedPiece heard, RecordingTruth truth, TimeSignature signature)
    {
        GridHint hint = PlayerHint(truth, signature) with { Signature = null, Pickup = (int)(truth.Pickup / BarGrid.StepTicks) };
        return RecordingBars.Heard(heard, new GridSearch { Hint = hint }, signature).Piece;
    }

    /// <summary>
    /// A1, з-3's frame: the bars and beats from the piece's Notes, aligned with the notes heard (<see cref="RecordingFrame"/>),
    /// without the Notes' rhythm and hands of A2.
    /// </summary>
    public static ImportedPiece Frame(ImportedPiece heard, ImportedPiece print) => RecordingFrame.Find(heard, print, "print").Grid is { Reference: { } reference } grid
        ? Transcribed.Mark((grid with { Reference = reference with { Places = [] } }).Apply(heard))
        : Rhythm(heard, print);

    /// <summary>A2, з-4: the frame from the Notes with their rhythm and hands, as the app writes it (<see cref="RecordingFrame.Heard"/>).</summary>
    public static ImportedPiece Rhythm(ImportedPiece heard, ImportedPiece print) => RecordingFrame.Heard(heard, print, "print").Piece;

    /// <summary>
    /// The upper bound for A1: the print's bars and beats exactly as played (the truth), laid on the notes heard as the
    /// prototype did (a grid from the first beat of the print, one beat a beat of the truth); null when the print changes its
    /// beat or metre, which a grid cannot follow.
    /// </summary>
    public static ImportedPiece? TruthGrid(ImportedPiece heard, RecordingTruth truth, TimeSignature signature)
    {
        int unit = truth.Beats[0].Unit;
        bool oneMetre = truth.Beats.Where(beat => beat.Ordinal > 0).Select(beat => beat.Ordinal).Distinct().All(ordinal => truth.BarTicks(ordinal) == signature.BarTicks);
        if (!oneMetre || truth.Beats.Any(beat => beat.Unit != unit) || signature.BarTicks % unit != 0)
        {
            return null;
        }

        long first = (long)Math.Round(truth.Beats[0].Seconds * 1e6);
        long[] beats = [.. truth.Beats.Select(beat => (long)Math.Round(beat.Seconds * 1e6) - first)];
        int steps = (int)(unit / BarGrid.StepTicks);
        int sixteenth = (int)Math.Clamp((beats[^1] / (beats.Length - 1)) / steps, BarGrid.ShortestSixteenth, BarGrid.LongestSixteenth);
        Tick origin = HeardClock.OfEngine(heard.Midi!).TickAt(first);
        var grid = new BarGrid(origin, sixteenth, signature, [(int)(truth.Pickup / BarGrid.StepTicks)], beats, steps);
        return grid.Apply(heard);
    }
}