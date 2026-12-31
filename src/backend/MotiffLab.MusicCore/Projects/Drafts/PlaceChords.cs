using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The chords an accompaniment of a draft's place stands on: one a bar, those the app shows over the piece's notes
/// (<see cref="ChordRound"/>), the musician's own among them. A chord the app is unsure of is not named and stays silent.
/// </summary>
internal static class PlaceChords
{
    /// <summary>The chords of the bars of <paramref name="written"/>, from the piece's harmony where the place is in its notes (<paramref name="inPiece"/>), else read from the place's own notes.</summary>
    /// <param name="harmony">The piece's harmony lane, as the notes' screen shows it.</param>
    public static IReadOnlyList<AccompanimentChord> Of(SourceMusic written, TickSpan? inPiece, Func<PieceDna> harmony, MeterMap meter)
    {
        ArgumentNullException.ThrowIfNull(written);
        ArgumentNullException.ThrowIfNull(harmony);
        return inPiece is { } span && InBars(harmony(), meter, span, written.HasPickup) is { } chords && chords.Count == written.Bars.Count ? chords : Of(written);
    }

    /// <summary>The chords read from the notes of the place alone.</summary>
    public static IReadOnlyList<AccompanimentChord> Of(SourceMusic written) => written.Notes.Count == 0
        ? [.. written.Bars.Select(static _ => AccompanimentChord.Silence)]
        : InBars(PieceDna.HarmonyOf(written.Notes, written.Meter, written.Keys, written.End), written.Meter, new TickSpan(Tick.Zero, written.End.Value), written.HasPickup);

    /// <summary>A pickup is silent, whatever chord it hints at: the accompaniment comes in with the first whole bar.</summary>
    private static IReadOnlyList<AccompanimentChord> InBars(PieceDna harmony, MeterMap meter, TickSpan place, bool pickup) =>
        [.. ChordRound.Of(harmony, meter, place, Words.English).Select((bar, index) => index == 0 && pickup ? AccompanimentChord.Silence
            : Accompaniment.ChordOf(bar, harmony.Harmony.FirstOrDefault(chord => chord.Bar == bar.Bar)))];
}
