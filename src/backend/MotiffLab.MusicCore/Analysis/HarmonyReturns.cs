using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// «Где ещё звучит эта гармония» (v1.17 plan item 1): the selection's chords as a move, by the one chain rule
/// the map's progressions are made of (<see cref="ChordProgressions.Chains"/>; the longest chain of its bars, two chords at
/// least), and every other place of the piece where the same succession is heard by step and function in the key of that
/// place, so a return in another key is found and says which. An unclear chord breaks a chain, so it never matches; the
/// selection itself, a place overlapping it and a place overlapping the one before are not listed. Each place is named by the
/// name the musician gave its phrase or part, its bars after it, or by its bars; never by a letter of the app's own form.
/// Only the words of what the lane holds; pure.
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
    /// chords in a row. Where nothing is found and half the chords it would be found by have no name, the fact says that
    /// instead, uncertain and with no place. Inferred: the chords are the harmony finder's.
    /// </summary>
    /// <param name="map">The piece's harmony lane (<see cref="PieceDna.HarmonyOf"/>).</param>
    /// <param name="notes">The notes the lane was read from, which each place rings.</param>
    /// <param name="own">The musician's phrases, whose names name the places in them.</param>
    /// <param name="reading">Their sections, whose names name the places no phrase does.</param>
    internal static MotifFact? Fact(PieceDna map, IReadOnlyList<Note> notes, int firstBar, int lastBar, OwnPhrases own, Words w, OwnReading? reading = null)
    {
        ArgumentNullException.ThrowIfNull(map);
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(own);
        if (ChordProgressions.Chains(map, firstBar, lastBar).MaxBy(static chain => chain.Count) is not { Count: >= 2 } moves)
        {
            return Unanswered(map, firstBar, lastBar, w);
        }

        List<ChordProgressions.Link[]> found = Found(map, moves, firstBar, lastBar);
        if (found.Count == 0 && (Unanswered(map, firstBar, lastBar, w) ?? Unanswered(map, map.FirstBar, map.LastBar, w)) is { } unanswered)
        {
            return unanswered;
        }

        string what = Said(moves, w);
        string text = found.Count == 0
            ? w.T($"{what}: this move is heard nowhere else.", $"{what}: этот ход больше нигде не звучит.")
            : w.T($"{what} is heard {More(found.Count)}", $"{what} звучит ещё {w.Times(found.Count)}")
                + (found.Count > MostPlaces ? w.T($"; the first {MostPlaces} here.", $"; здесь первые {MostPlaces}.") : ".");
        string basis = w.T(
            "The selection's chords bar by bar as the piece map reads them: in each bar the chord held longest, by its triad; an unclear chord breaks the move. The same succession is looked for in the whole piece by step and function in the key of each place, so it is found in another key too.",
            "Аккорды выделения по тактам, как их читает карта пьесы: в каждом такте аккорд, звучащий дольше всех, по трезвучию; неуверенный аккорд прерывает ход. Тот же ход ищется во всей пьесе по ступеням и функциям в тональности каждого места, поэтому находится и в другой тональности.");
        var fact = new MotifFact(FactId, FactLens.Harmony, FactCertainty.Inferred, text, basis)
        {
            Places = [.. found.Take(MostPlaces).Select(links => Place(map, notes, links, moves[0].Source.Key, span => own.NameOf(span) ?? reading?.NameOf(span), w))],
        };
        return OwnInMove.On(fact, map, [.. found.Take(MostPlaces).Append([.. moves]).Select(static links => (links[0].FirstBar, links[^1].LastBar))]);
    }

    /// <summary>
    /// Why there is no answer, where half the chords of the bars or more have no name (board B-05): a move pieced together
    /// from the rest would be a guess, and so would "nowhere else". Null where most have one, or no chord is read.
    /// </summary>
    private static MotifFact? Unanswered(PieceDna map, int firstBar, int lastBar, Words w)
    {
        DnaChord[] chords = [.. map.Harmony.Where(chord => chord.Bar >= firstBar && chord.Bar <= lastBar)];
        int unnamed = chords.Count(static chord => !chord.Clear);
        if (unnamed == 0 || unnamed * 2 < chords.Length)
        {
            return null;
        }

        bool piece = firstBar == map.FirstBar && lastBar == map.LastBar;
        string where = piece ? w.T("of the piece", "пьесы") : w.T("of this place", "этого места");
        string text = w.T($"No answer: {unnamed} of the {chords.Length} chords {where} have no name.", $"Ответа нет: без имени {unnamed} из {chords.Length} аккордов {where}.");
        return new MotifFact(FactId, FactLens.Harmony, FactCertainty.Uncertain, text, w.T(
            "A move is looked for by the chords the piece map names; with half of them unsure, looking by the rest would be a guess.",
            "Ход ищется по аккордам, которым карта пьесы дала имя; когда половина из них неуверенная, искать по остальным значило бы гадать."));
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

    /// <summary>What a chord is in its key, by which one move is another heard elsewhere.</summary>
    internal static (string, HarmonicFunction) Step(ChordProgressions.Link link) => (link.Chord.Degree, link.Chord.Function);

    /// <summary>"Am → E → Am · T → D → T": the move by its chords and its steps, cut after <see cref="MostNamed"/> chords; also «Сам»'s «Аккорды» (<see cref="TryFirstHints"/>).</summary>
    internal static string Said(IReadOnlyList<ChordProgressions.Link> moves, Words w)
    {
        ChordProgressions.Link[] named = [.. moves.Take(MostNamed)];
        string more = moves.Count > MostNamed ? " → …" : "";
        return $"{ChordProgressions.SymbolsOf(named.Select(static link => link.Chord))}{more} · {ChordProgressions.StepsOf(named, w)}{more}";
    }

    /// <summary>
    /// A place: its whole bars, by the name the musician gave the phrase, part or section holding them, the bars after it («Тема»,
    /// «такты 9–12»), or by the bars alone; the key it is heard in where that is another («…, в до мажоре»).
    /// </summary>
    private static FactPlace Place(PieceDna map, IReadOnlyList<Note> notes, ChordProgressions.Link[] links, MusicalKey selected, Func<TickSpan, string?> nameOf, Words w)
    {
        int first = links[0].FirstBar;
        int last = links[^1].LastBar;
        TickSpan span = ChordProgressions.Span(map, first, last);
        MusicalKey key = links[0].Source.Key;
        string? other = key != selected ? key.InKeyIn(w) : null;
        string inKey = other is null ? "" : $", {other}";
        string[] ids = [.. notes.Where(note => note.Span.Onset >= span.Onset && note.Span.Onset < span.End)
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)
            .Select(static note => note.Id)];
        return nameOf(span) is { } name
            ? new FactPlace(name + inKey, span, ids) { Bars = w.Bars(first, last), InKey = other }
            : new FactPlace(Words.Capitalize(w.Bars(first, last)) + inKey, span, ids) { InKey = other };
    }
}