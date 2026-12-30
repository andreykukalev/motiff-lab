using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant.Answers;

namespace MotiffLab.MusicCore.Assistant.Ready;

/// <summary>The ready questions about the whole piece (canvas NT-16): how it is built, and what comes back in it.</summary>
internal sealed class PieceAnswers(ReadyReading reading)
{
    private readonly Words _words = reading.Words;

    public IReadOnlyList<ReadyAnswer> All() => [.. new[] { BuiltAnswer(), RepeatsAnswer() }.OfType<ReadyAnswer>()];

    /// <summary>
    /// «Как устроена пьеса?»: its key, length and stops; the sections the musician marked, else the stretches of its keys. The
    /// app reads no form of its own (decision record 0043), so it claims none. Null where no key is read.
    /// </summary>
    private ReadyAnswer? BuiltAnswer()
    {
        PieceDna map = reading.Map;
        if (map.Keys.Count == 0)
        {
            return null;
        }

        int full = map.Cadences.Count(static stop => stop.Kind == CloseKind.Full);
        int half = map.Cadences.Count - full;
        string bars = _words.Count(map.LastBar - Math.Max(1, map.FirstBar) + 1, "bar", "bars", "такт", "такта", "тактов");
        string stops = map.Cadences.Count == 0
            ? _words.T("The app found no stops in it.", "Остановок приложение в ней не нашло.")
            : half == 0 ? _words.T($"The music comes to rest {_words.Times(full)}.", $"Музыка успокаивается {_words.Times(full)}.")
            : full == 0 ? _words.T($"The music pauses {_words.Times(half)}; the app found no full stop.", $"Музыка замирает в ожидании {_words.Times(half)}, полных остановок приложение не нашло.")
            : _words.T($"The music comes to rest {_words.Times(full)} and pauses {_words.Times(half)}.", $"Музыка успокаивается {_words.Times(full)}, замирает в ожидании {_words.Times(half)}.");
        return new ReadyAnswer("piece.built", _words.T("How is the piece built?", "Как устроена пьеса?"), ReadyReading.Answer(
            reading.Likely(_words.T($"it begins {map.Keys[0].Key.InKeyIn(_words)}, {bars} long.", $"она начинается {map.Keys[0].Key.InKeyIn(_words)}, в ней {bars}.")),
            [stops, .. Stretches()]));
    }

    /// <summary>The musician's sections by their names, else the keys where there is more than one; each under a line that says which.</summary>
    private IEnumerable<object> Stretches()
    {
        AnswerRow[] sections = [.. reading.Piece.OwnReading.Sections.Select(section => (Bars: reading.Piece.BarsOf(section.Span), section.Name))
            .Select(section => new AnswerRow(reading.Bars(section.Bars.From, section.Bars.To), section.Name ?? _words.T("a section with no name", "раздел без имени")))];
        if (sections.Length > 0)
        {
            return [_words.T("Your sections:", "Ваши разделы:"), new AnswerRows(sections, Chords: false)];
        }

        IReadOnlyList<DnaKey> keys = reading.Map.Keys;
        return keys.Count < 2 ? [] :
        [
            _words.T("Its keys:", "Тональности:"),
            new AnswerRows([.. keys.Take(ReadyReading.MostPlaces).Select(key => new AnswerRow(reading.Bars(key.FirstBar, key.LastBar), key.Key.NameIn(_words)))], Chords: false),
            .. reading.Cut(keys.Count) is { } cut ? new object[] { cut } : [],
        ];
    }

    /// <summary>«Что в ней повторяется?»: the openings heard again (<see cref="IdeaFinder"/>), the most often heard first; null where there is none.</summary>
    private ReadyAnswer? RepeatsAnswer()
    {
        DnaIdea[] ideas = [.. reading.Map.Ideas.Where(static idea => idea.Occurrences.Count > 1)];
        if (ideas.Length == 0)
        {
            return null;
        }

        DnaIdea most = ideas[0];
        IdeaOccurrence[] again = [.. most.Occurrences.Where(place => place.Span.Onset != most.Span.Onset)];
        AnswerPlace[] places = [.. again.Take(ReadyReading.MostPlaces).Select(place => reading.Bars(place.FirstBar, place.LastBar))];
        AnswerRow[] others = [.. ideas.Skip(1).Select(idea => new AnswerRow(
            reading.Bars(idea.FirstBar, idea.LastBar),
            reading.More(idea.Occurrences.Count - 1)))];
        return new ReadyAnswer("piece.repeats", _words.T("What comes back in it?", "Что в ней повторяется?"), ReadyReading.Answer(
            reading.Likely(_words.T(
                $"what comes back most often is what is heard {reading.In(most.FirstBar, most.LastBar)}: {reading.More(again.Length)}.",
                $"чаще всего возвращается то, что звучит {reading.In(most.FirstBar, most.LastBar)}: {reading.More(again.Length)}.")),
            [
                new AnswerPlaces(places),
                reading.Cut(again.Length),
                others.Length > 0 ? _words.T("Also heard again:", "Возвращаются и другие места:") : null,
                others.Length > 0 ? new AnswerRows(others, Chords: false) : null,
                reading.Doubt(ideas.SelectMany(static idea => idea.Occurrences).SelectMany(static place => place.NoteIds)),
            ],
            reading.Hear([reading.Bars(most.FirstBar, most.LastBar), .. places])));
    }
}