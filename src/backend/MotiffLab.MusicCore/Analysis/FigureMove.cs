using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The chords a hand's figure plays through, said after it as a move (<see cref="HandFigures"/>). Pure.</summary>
internal static class FigureMove
{
    /// <summary>The chords named at most as a move: more would be a list, not a move.</summary>
    private const int MostChords = 4;

    /// <summary>
    /// The move of <paramref name="bars"/>: ", a chord a bar: Am → E → Am" where each bar holds one and the next differs;
    /// " — Am" for one; empty where a bar's chord is unclear or missing, or the move would name more than
    /// <see cref="MostChords"/>; with the musician's chords among those it names.
    /// </summary>
    public static (string Text, IReadOnlyList<OwnChord> Own) Of((int First, int Last) bars, IReadOnlyList<Note> chosen, MeterMap meter, IReadOnlyList<ChordSpan> chords, MusicalKey key, Words w)
    {
        ChordSpan?[] held = [.. Enumerable.Range(bars.First, bars.Last - bars.First + 1).Select(bar => BarChord.Of(chords, chosen, meter.GetBar(bar).Span))];
        if (held.Any(static chord => chord is not { IsUncertain: false }))
        {
            return ("", []);
        }

        string[] named = [.. held.Select(chord => Symbol(chord!, key))];
        string[] moves = [.. named.Where((symbol, i) => i == 0 || symbol != named[i - 1])];
        if (moves.Length > MostChords)
        {
            return ("", []);
        }

        bool eachBar = named.Length > 1 && moves.Length == named.Length;
        string text = moves.Length == 1 ? $" — {moves[0]}"
            : w.Say("analysis.figureMove.aChordABar", ("eachBar", eachBar), ("moves", string.Join(" → ", moves)));
        return (text, [.. held.Select(static chord => chord!.Own).OfType<OwnChord>()]);
    }

    /// <summary>The chord as a move names it, on the musician's letter where it is theirs.</summary>
    private static string Symbol(ChordSpan chord, MusicalKey key)
    {
        ChordLabel plainer = ChordProgressions.Triad(chord.Chord);
        return chord.Own?.SymbolOf(plainer) ?? plainer.Symbol(key);
    }
}