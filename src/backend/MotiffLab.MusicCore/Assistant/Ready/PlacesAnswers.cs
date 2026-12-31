using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Context;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Ready;

/// <summary>
/// The ready questions about several places (canvas NT-14; brief 4.14.10): how the notes of two differ
/// (<see cref="PlaceComparison"/>, a fact of the notes, with no reading of why), and what the harmony of all of them has in common.
/// </summary>
internal sealed class PlacesAnswers
{
    /// <summary>The most stretches of other notes listed.</summary>
    private const int MostRows = 6;

    private readonly ReadyReading _reading;
    private readonly Words _words;
    private readonly IReadOnlyList<TickSpan> _places;
    private readonly (int From, int To)[] _bars;

    public PlacesAnswers(ReadyReading reading, IReadOnlyList<TickSpan> places)
    {
        _reading = reading;
        _words = reading.Words;
        _places = places;
        _bars = [.. places.Select(reading.Piece.BarsOf).Select(bars => (bars.From, Math.Min(bars.To, reading.Map.LastBar)))];
    }

    public IReadOnlyList<ReadyAnswer> All() =>
        [.. new[] { _places is [var first, var second] ? NotesAnswer(first, second) : null, HarmonyAnswer() }.OfType<ReadyAnswer>()];

    /// <summary>«Послушать все места подряд», the places asked about.</summary>
    private AnswerAction? Hear => _reading.Hear([.. _bars.Select(bars => _reading.Bars(bars.From, bars.To))]);

    /// <summary>«Чем различаются ноты?»: how many bars hold the same notes, and beside each other the stretches that do not.</summary>
    private ReadyAnswer NotesAnswer(TickSpan first, TickSpan second)
    {
        PlaceComparison compared = PlaceComparison.Of(_reading.Piece.Notes, _reading.Piece.Meter, first, second);
        ComparedBar[] pairs = [.. compared.Bars.Where(static bar => bar is { First.Before: false, Second.Before: false })];
        int same = pairs.Count(static bar => bar.Same);

        // Where hardly anything is common, all of it would be listed: that is said instead (brief 4.6.8).
        (ComparedBar From, ComparedBar To)[] other = compared.Are is PlacesAre.LittleInCommon or PlacesAre.OtherMeter ? [] : [.. Runs(pairs)];
        ComparedBar[] lone = [.. compared.Bars.Where(static bar => bar.First is null || bar.Second is null)];
        return new ReadyAnswer("places.notes", _words.T("How do the notes differ?", "Чем различаются ноты?"), ReadyReading.Answer(
            Lead(compared, same, pairs.Length),
            [
                same < pairs.Length && other.Length == 0 && same > 0 ? _words.T("They have little in common, so there is nothing to lay side by side.", "Общего мало, поэтому сравнивать такт за тактом нечего.") : null,
                other.Length > 0 ? _words.T("Other notes are here:", "Другие ноты здесь:") : null,
                other.Length > 0 ? Table(other.Take(MostRows)) : null,
                other.Length > MostRows ? _words.T($"The first {MostRows} here.", $"Здесь первые {MostRows}.") : null,
                lone.Count(static bar => bar.First is not null) is var more and > 0 ? Longer(more, first: true) : null,
                lone.Count(static bar => bar.Second is not null) is var others and > 0 ? Longer(others, first: false) : null,
                _reading.Doubt(_reading.Piece.Notes.Where(note => first.Contains(note.Span.Onset) || second.Contains(note.Span.Onset)).Select(static note => note.Id)),
            ],
            Hear));
    }

    /// <summary>How many of the bars that stand beside each other hold the same notes, and that the second place is the first in another key.</summary>
    private string Lead(PlaceComparison compared, int same, int pairs)
    {
        if (compared.Are == PlacesAre.OtherMeter)
        {
            return _words.T("The two places are in different meters, so their bars are not compared.", "Размер в этих двух местах разный, поэтому такты не сравниваются.");
        }

        string lead = same > 0 && same == pairs
            ? _words.T("Bar by bar the notes are the same.", "Такт за тактом ноты одинаковые.")
            : same == 0
                ? _words.T("The two places have no bar with the same notes.", "Одинаковых по нотам тактов в этих двух местах нет.")
                : _words.T($"The notes are the same in {same} of {pairs} bars.", $"Одинаковых тактов {same} из {pairs}.");
        return compared.Semitones == 0
            ? lead
            : ComparisonWords.Moved(compared.Semitones, _words) + (compared.Are == PlacesAre.Same ? "." : _words.T(", with differences: ", ", с отличиями: ") + char.ToLowerInvariant(lead[0]) + lead[1..]);
    }

    /// <summary>The pairs with other notes that follow one another, together.</summary>
    private static IEnumerable<(ComparedBar From, ComparedBar To)> Runs(ComparedBar[] pairs)
    {
        for (int from = 0; from < pairs.Length; from++)
        {
            if (pairs[from].Same)
            {
                continue;
            }

            int to = from;
            while (to + 1 < pairs.Length && !pairs[to + 1].Same)
            {
                to++;
            }

            yield return (pairs[from], pairs[to]);
            from = to;
        }
    }

    /// <summary>The stretches beside each other, a column a place, under its name.</summary>
    private AnswerTable Table(IEnumerable<(ComparedBar From, ComparedBar To)> runs) => new(
        [.. _places.Select((place, index) => NameOf(place, index))],
        [.. runs.Select(run => (IReadOnlyList<IReadOnlyList<AnswerInline>>)[[_reading.Link(run.From.First!.Value.Number, run.To.First!.Value.Number)], [_reading.Link(run.From.Second!.Value.Number, run.To.Second!.Value.Number)]])]);

    private string Longer(int bars, bool first)
    {
        string name = NameOf(_places[first ? 0 : 1], first ? 0 : 1);
        string count = _words.Count(bars, "bar", "bars", "такт", "такта", "тактов");
        return _words.T($"“{name}” is {count} longer.", $"«{name}» длиннее на {count}.");
    }

    /// <summary>«Тема», «Фраза 2», «трудный поворот»: the name the musician gave the place, else its number, else its bars.</summary>
    private string NameOf(TickSpan place, int index) =>
        _reading.Piece.OwnPhrases.Matching(place) is { } own ? AskedPlace.NameOf(own, _words)
        : (_reading.Piece.Project?.Bookmarks ?? []).FirstOrDefault(bookmark => bookmark.Span == place)?.Title
        ?? _reading.Link(_bars[index].From, _bars[index].To).Text;

    /// <summary>
    /// «Что общего в гармонии?»: the longest move heard in every one of the places by its steps, so in another key too; else the
    /// chords they share, else that they share none. Null where a place has no chord with a name, or half of its chords have none.
    /// </summary>
    private ReadyAnswer? HarmonyAnswer()
    {
        PieceDna map = _reading.Map;
        if (_bars.Any(bars => map.Harmony.Where(chord => chord.Bar >= bars.From && chord.Bar <= bars.To).ToArray() is var chords && chords.Count(static chord => chord.Clear) * 2 <= chords.Length))
        {
            return null;
        }

        string question = _words.T("What does the harmony have in common?", "Что общего в гармонии?");
        if (CommonMove(map) is { } heard)
        {
            AnswerRow[] rows = [.. heard.Select(links => new AnswerRow(_reading.Bars(links[0].FirstBar, links[^1].LastBar), ChordProgressions.SymbolsOf(links.Select(static link => link.Chord)))).DistinctBy(static row => row.Bars)];
            bool moved = heard.Any(links => links[0].Source.Key != heard[0][0].Source.Key);
            return new ReadyAnswer("places.harmony", question, ReadyReading.Answer(
                _reading.Likely(moved
                    ? _words.T("the same move of the harmony is heard in each, in another key.", "в каждом звучит один и тот же ход гармонии, в разных тональностях.")
                    : _words.T("the same move of the harmony is heard in each.", "в каждом звучит один и тот же ход гармонии.")),
                [new AnswerRows(rows, Chords: true)],
                _reading.Hear([.. rows.Select(static row => row.Bars)])));
        }

        string[] shared = [.. _bars.Select(bars => MainChords.Of(map, bars.From, bars.To).Select(static chord => chord.Symbol)).Aggregate(static (common, chords) => common.Intersect(chords))];
        return new ReadyAnswer("places.harmony", question, ReadyReading.Answer(
            _reading.Likely(shared.Length == 0
                ? _words.T("these places have no chord in common.", "общих аккордов в этих местах нет.")
                : _words.T($"the places share the {(shared.Length == 1 ? "chord" : "chords")} {_words.Joined(shared)}, but no move of the harmony.", $"в этих местах {(shared.Length == 1 ? "общий аккорд" : "общие аккорды")} {_words.Joined(shared)}, а общего хода нет.")),
            [],
            Hear));
    }

    /// <summary>Where the longest move that all the places hold is heard first in each; null where they share none of two chords.</summary>
    private ChordProgressions.Link[][]? CommonMove(PieceDna map)
    {
        ChordProgressions.Link[][][] chains = [.. _bars.Select(bars => ChordProgressions.Chains(map, bars.From, bars.To).Select(static chain => chain.ToArray()).ToArray())];
        for (int length = chains[0].Select(static chain => chain.Length).DefaultIfEmpty().Max(); length >= 2; length--)
        {
            foreach (ChordProgressions.Link[] move in Moves(chains[0], length))
            {
                ChordProgressions.Link[]?[] heard = [.. chains.Select(place => Moves(place, length).FirstOrDefault(links => links.Select(HarmonyReturns.Step).SequenceEqual(move.Select(HarmonyReturns.Step))))];
                if (heard.All(static links => links is not null))
                {
                    return heard!;
                }
            }
        }

        return null;
    }

    private static IEnumerable<ChordProgressions.Link[]> Moves(ChordProgressions.Link[][] chains, int length) =>
        chains.SelectMany(chain => Enumerable.Range(0, Math.Max(0, chain.Length - length + 1)).Select(start => chain[start..(start + length)]));
}