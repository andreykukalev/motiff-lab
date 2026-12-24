using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>One chord the finder read: where it sounds, which chord, its bass, how sure the reading is and what else it could be.</summary>
/// <param name="Bass">The lowest note sounding where the chord starts, which gives its inversion.</param>
/// <param name="Confidence">How far the reading is ahead of the next one, from 0 to 99; below <see cref="HarmonyAnalyzer.ClearConfidence"/> it is uncertain.</param>
/// <param name="Alternatives">Up to two other readings that fit nearly as well, best first (FR-A8).</param>
/// <param name="NoteIds">The notes that start in the chord's span, in time order, then by pitch.</param>
public sealed record ChordSpan(TickSpan Span, ChordLabel Chord, Pitch Bass, int Confidence, IReadOnlyList<ChordLabel> Alternatives, IReadOnlyList<string> NoteIds)
{
    /// <summary>0 for root position, 1–3 for the first to third inversion; −1 when the bass is not a chord tone.</summary>
    public int Inversion => Chord.Position(Bass.PitchClass);

    /// <summary>The musician's own chord where this is one (decision record 0046): a fact, shown as they wrote it and never in doubt; null for a chord read.</summary>
    internal OwnChord? Own { get; init; }

    /// <summary>The symbol with the bass when it is not the root: "E/G♯"; the musician's as they set it.</summary>
    public string Symbol(MusicalKey spelling) => Own?.Symbol ?? Chord.Symbol(spelling, Bass.PitchClass);

    /// <summary>
    /// "Rests on recognised notes still to check in bar 5." when some of the chord's notes are recognised notes the
    /// player has still to check (<see cref="NoteDoubt"/>, #352); null otherwise. The finder leaves it null.
    /// </summary>
    public string? Doubt { get; init; }

    /// <summary>Whether the chord is shown as uncertain: its reading is close, or it rests on notes still to check.</summary>
    public bool IsUncertain => Confidence < HarmonyAnalyzer.ClearConfidence || Doubt is not null;

    /// <summary>A chord the musician set is a fact, one read inferred at most.</summary>
    internal FactCertainty Certainty => Own is not null ? FactCertainty.Detected : IsUncertain ? FactCertainty.Uncertain : FactCertainty.Inferred;

    public bool Equals(ChordSpan? other) =>
        other is not null && Span == other.Span && Chord == other.Chord && Bass == other.Bass && Confidence == other.Confidence
        && Alternatives.SequenceEqual(other.Alternatives) && NoteIds.SequenceEqual(other.NoteIds, StringComparer.Ordinal)
        && Doubt == other.Doubt && Own == other.Own;

    public override int GetHashCode() => HashCode.Combine(Span, Chord, Bass, Confidence);
}