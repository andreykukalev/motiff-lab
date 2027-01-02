using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What a bar of the chords' round does (<see cref="ChordRound"/>).</summary>
public enum ChordRoundState
{
    /// <summary>The app named the bar's chord: it sounds.</summary>
    Sounds,

    /// <summary>The bar holds no chord: nothing sounds.</summary>
    Silent,

    /// <summary>The bar's chord is too unsure to name: it stays silent, and the musician is told (rule 13).</summary>
    Unnamed,
}

/// <summary>A bar of a place in the chords' round.</summary>
/// <param name="Bar">The bar's printed number.</param>
/// <param name="Span">The part of the bar the place holds.</param>
/// <param name="Symbol">The chord as the harmony lane spells it ("Am"); empty unless it <see cref="ChordRoundState.Sounds"/>.</param>
/// <param name="Name">The chord in words («ля минор»); empty where the lane's words do not name its kind.</param>
/// <param name="Pitches">The chord in close position around middle C, from its bass; none unless it sounds.</param>
public sealed record ChordRoundBar(int Bar, TickSpan Span, ChordRoundState State, string Symbol, string Name, IReadOnlyList<int> Pitches)
{
    /// <summary>What the chord does in its key, as the harmony lane reads it; none unless it sounds.</summary>
    public HarmonicFunction Function { get; init; }

    /// <summary>Whether the musician said the chord (decision record 0046) and the app did not read it.</summary>
    public bool Own { get; init; }

    /// <summary>The chord itself, for the bass under it (<see cref="PlayNow"/>); not in the answer.</summary>
    internal ChordLabel Chord { get; init; }
}

/// <summary>
/// «Аккорды по кругу» (brief 4.4.15; canvas B-49): the chords of a place as an accompaniment for the musician's own
/// playing. The chords are the harmony lane's, one a bar (<see cref="PieceDna.HarmonyOf"/>), in the bars where the
/// piece has them; each sounds once where the harmony changes, as a block chord at the piano, and holds until the next
/// change or a bar that does not sound. The app reads chords as a guess, so a chord it is not sure of is not named and
/// stays silent, as a bar with no chord does. No melody, no figuration, no bass line of its own. Pure.
/// </summary>
public static class ChordRound
{
    /// <summary>How loud a chord of the round is struck: a plain mezzo forte.</summary>
    public const int Velocity = 72;

    /// <summary>The bars of <paramref name="place"/> in order, each with what it does in the round, from <paramref name="harmony"/>'s lane.</summary>
    public static IReadOnlyList<ChordRoundBar> Of(PieceDna harmony, MeterMap meter, TickSpan place, Words words)
    {
        ArgumentNullException.ThrowIfNull(harmony);
        ArgumentNullException.ThrowIfNull(meter);
        var bars = new List<ChordRoundBar>();
        int last = meter.BarAt(new Tick(place.End.Value - 1)).Number;
        for (int number = meter.BarAt(place.Onset).Number; number <= last; number++)
        {
            TickSpan bar = meter.GetBar(number).Span;
            TickSpan held = TickSpan.FromBounds(bar.Onset > place.Onset ? bar.Onset : place.Onset, bar.End < place.End ? bar.End : place.End);
            DnaChord? chord = harmony.Harmony.FirstOrDefault(each => each.Bar == number);
            bars.Add(chord switch
            {
                null => new ChordRoundBar(number, held, ChordRoundState.Silent, "", "", []),
                { Clear: false } => new ChordRoundBar(number, held, ChordRoundState.Unnamed, "", "", []),
                _ => new ChordRoundBar(number, held, ChordRoundState.Sounds, chord.Symbol, Said(chord, words), HarmonyMap.Voicing(chord)) { Function = chord.Function, Chord = chord.Chord, Own = chord.Own is not null },
            });
        }

        return bars;
    }

    /// <summary>The chord in words, by the harmony map's one wording; empty for a seventh chord it has no words for.</summary>
    private static string Said(DnaChord chord, Words words) =>
        chord.Chord.Quality is ChordQuality.Major7 or ChordQuality.Minor7 or ChordQuality.HalfDiminished7 ? "" : HarmonyMap.Name(chord.Chord, chord.Key, words);

    /// <summary>
    /// What sounds of <paramref name="bars"/>: one block chord where the harmony changes, held over the bars that keep
    /// it. Each note is the app's inference, never an imported one.
    /// </summary>
    public static IReadOnlyList<Note> Strokes(IReadOnlyList<ChordRoundBar> bars)
    {
        ArgumentNullException.ThrowIfNull(bars);
        var notes = new List<Note>();
        for (int i = 0; i < bars.Count; i++)
        {
            ChordRoundBar first = bars[i];
            if (first.State != ChordRoundState.Sounds)
            {
                continue;
            }

            int end = i;
            while (end + 1 < bars.Count && bars[end + 1].State == ChordRoundState.Sounds && bars[end + 1].Symbol == first.Symbol)
            {
                end++;
            }

            notes.AddRange(Struck(first, first.Pitches, TickSpan.FromBounds(first.Span.Onset, bars[end].Span.End)));
            i = end;
        }

        return notes;
    }

    /// <summary><paramref name="pitches"/> struck together in <paramref name="bar"/> and held over <paramref name="span"/>: the app's inference.</summary>
    internal static IEnumerable<Note> Struck(ChordRoundBar bar, IReadOnlyList<int> pitches, TickSpan span) => pitches.Select((pitch, tone) => new Note
    {
        Id = $"round_{bar.Bar}_{tone}",
        Pitch = new Pitch(pitch),
        Span = span,
        Velocity = Velocity,
        Track = 0,
        Attribution = Attribution.Inferred(HarmonyAnalyzer.ClearConfidence / 100.0),
    });
}