using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// «Где ещё звучит эта гармония» (v1.17 plan item 1, lead decision 1): the selection's chords as a move, by the one chain rule
/// the map's progressions are made of (<see cref="ChordProgressions.Chains"/>; the longest chain of its bars, two chords at
/// least), and every other place of the piece where the same succession is heard by step and function in the key of that
/// place, so a return in another key is found and says which. An unclear chord breaks a chain, so it never matches; the
/// selection itself, a place overlapping it and a place overlapping the one before are not listed. Each place is named by its
/// role in the form (<see cref="FormPlaces"/>), its bars after it. Only the words of what the lane holds; pure.
/// </summary>
internal static class HarmonyReturns
{
    /// <summary>The fact's id (understand's "returns").</summary>
    public const string FactId = "harmony.returns";

    /// <summary>The places listed at most; the text counts them all.</summary>
    public const int MostPlaces = 8;

    /// <summary>The chords of the move the text names before "…" (a selection of many bars): more would be a list, not a move.</summary>
    private const int MostNamed = 6;

    /// <summary>
    /// The selection's move and where else it is heard, a place each (at most <see cref="MostPlaces"/>), or the line that it is
    /// heard nowhere else; null where bars <paramref name="firstBar"/> to <paramref name="lastBar"/> hold fewer than two clear
    /// chords in a row. Inferred: the chords are the harmony finder's.
    /// </summary>
    /// <param name="map">The piece's harmony lane and form (<see cref="PieceDna.HarmonyOf"/>).</param>
    /// <param name="notes">The notes the lane was read from, which each place rings.</param>
    public static MotifFact? Fact(PieceDna map, IReadOnlyList<Note> notes, MeterMap meter, int firstBar, int lastBar, Words w)
    {
        ArgumentNullException.ThrowIfNull(map);
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        if (ChordProgressions.Chains(map, firstBar, lastBar).MaxBy(static chain => chain.Count) is not { Count: >= 2 } moves)
        {
            return null;
        }

        List<ChordProgressions.Link[]> found = Found(map, moves, firstBar, lastBar);
        string what = Said(moves, w);
        string text = found.Count == 0
            ? w.T($"{what}: this move is heard nowhere else.", $"{what}: этот ход больше нигде не звучит.")
            : w.T($"{what} is heard {More(found.Count)}", $"{what} звучит ещё {w.Times(found.Count)}")
                + (found.Count > MostPlaces ? w.T($"; the first {MostPlaces} here.", $"; здесь первые {MostPlaces}.") : ".");
        string basis = w.T(
            "The selection's chords bar by bar as the piece map reads them: in each bar the chord held longest, by its triad; an unclear chord breaks the move. The same succession is looked for in the whole piece by step and function in the key of each place, so it is found in another key too.",
            "Аккорды выделения по тактам, как их читает карта пьесы: в каждом такте аккорд, звучащий дольше всех, по трезвучию; неуверенный аккорд прерывает ход. Тот же ход ищется во всей пьесе по ступеням и функциям в тональности каждого места, поэтому находится и в другой тональности.");
        return new MotifFact(FactId, FactLens.Harmony, FactCertainty.Inferred, text, basis)
        {
            Places = [.. found.Take(MostPlaces).Select(links => Place(map, notes, links, moves[0].Source.Key, w))],
        };
    }

    /// <summary>"once more", "twice more", "3 more times".</summary>
    private static string More(int count) => count switch
    {
        1 => "once more",
        2 => "twice more",
        _ => $"{count} more times",
    };

    /// <summary>
    /// Every run of links with the move's steps and functions in the whole piece's chains, in time order: none overlapping the
    /// selection's bars, nor the place found before.
    /// </summary>
    private static List<ChordProgressions.Link[]> Found(PieceDna map, List<ChordProgressions.Link> moves, int firstBar, int lastBar)
    {
        (string, HarmonicFunction)[] steps = [.. moves.Select(Step)];
        var found = new List<ChordProgressions.Link[]>();
        foreach (List<ChordProgressions.Link> chain in ChordProgressions.Chains(map, map.FirstBar, map.LastBar))
        {
            for (int start = 0; start + steps.Length <= chain.Count; start++)
            {
                ChordProgressions.Link[] links = [.. chain.Skip(start).Take(steps.Length)];
                bool overlaps = links[0].FirstBar <= lastBar && links[^1].LastBar >= firstBar
                    || (found.Count > 0 && links[0].FirstBar <= found[^1][^1].LastBar);
                if (!overlaps && links.Select(Step).SequenceEqual(steps))
                {
                    found.Add(links);
                }
            }
        }

        return found;
    }

    private static (string, HarmonicFunction) Step(ChordProgressions.Link link) => (link.Chord.Degree, link.Chord.Function);

    /// <summary>"Am → E → Am · T → D → T": the move by its chords and its steps, cut after <see cref="MostNamed"/> chords.</summary>
    private static string Said(List<ChordProgressions.Link> moves, Words w)
    {
        ChordProgressions.Link[] named = [.. moves.Take(MostNamed)];
        string more = moves.Count > MostNamed ? " → …" : "";
        return $"{ChordProgressions.SymbolsOf(named.Select(static link => link.Chord))}{more} · {ChordProgressions.StepsOf(named, w)}{more}";
    }

    /// <summary>
    /// A place: its whole bars, named by its role in the form with its bars after it («Середина раздела B», «такты 9–12»), its
    /// bars alone without a form; the key it is heard in where that is another («…, в до мажоре»).
    /// </summary>
    private static FactPlace Place(PieceDna map, IReadOnlyList<Note> notes, ChordProgressions.Link[] links, MusicalKey selected, Words w)
    {
        int first = links[0].FirstBar;
        int last = links[^1].LastBar;
        TickSpan span = ChordProgressions.Span(map, first, last);
        string name = FormPlaces.Name(map.Form, span, w);
        MusicalKey key = links[0].Source.Key;
        string inKey = key != selected ? $", {key.InKeyIn(w)}" : "";
        string[] ids = [.. notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)
            .Select(static note => note.Id)];
        return name.Length > 0
            ? new FactPlace(name + inKey, span, ids) { Bars = w.Bars(first, last) }
            : new FactPlace(Words.Capitalize(w.Bars(first, last)) + inKey, span, ids);
    }
}
