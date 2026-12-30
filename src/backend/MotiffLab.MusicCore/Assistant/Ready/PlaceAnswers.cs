using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Ready;

/// <summary>The ready questions about a place (canvas NT-13, B-05, B-07b, B-07c): where its harmony goes, where its music comes back, where it stops, where its harmony is heard elsewhere.</summary>
internal sealed class PlaceAnswers
{
    private const string Harmony = "place.harmony";
    private const string Returns = "place.returns";
    private const string Stops = "place.stops";
    private const string OtherStops = "place.otherStops";
    private const string SameHarmony = "place.sameHarmony";

    /// <summary>The most moves of the harmony an answer lists.</summary>
    private const int MostMoves = 6;

    /// <summary>The most chords a move is written with.</summary>
    private const int MostChords = 5;

    /// <summary>The most stops told one by one.</summary>
    private const int MostStops = 4;

    private readonly ReadyReading _reading;
    private readonly Words _words;
    private readonly TickSpan _place;
    private readonly int _from;
    private readonly int _to;

    public PlaceAnswers(ReadyReading reading, TickSpan place)
    {
        _reading = reading;
        _words = reading.Words;
        _place = place;
        (_from, int to) = reading.Piece.BarsOf(place);
        _to = Math.Min(to, reading.Map.LastBar);
    }

    public IReadOnlyList<ReadyAnswer> All()
    {
        ReadyAnswer? again = SameHarmonyAnswer();
        DnaCadence[] here = [.. _reading.Map.Cadences.Where(stop => _place.Contains(stop.At))];
        DnaCadence[] elsewhere = [.. _reading.Map.Cadences.Except(here)];
        return
        [
            .. new[] { HarmonyAnswer(again is not null), ReturnsAnswer() }.OfType<ReadyAnswer>(),
            .. here.Length > 0 ? new[] { StopsAnswer(here, elsewhere.Length > 0) } : [],
            .. again is not null ? new[] { again } : [],
            .. here.Length > 0 && elsewhere.Length > 0 ? new[] { OtherStopsAnswer(elsewhere) } : [],
        ];
    }

    /// <summary>A move of the harmony: the chords from bar <paramref name="From"/> to bar <paramref name="To"/>, and whether it comes back to its first.</summary>
    private sealed record Move(int From, int To, IReadOnlyList<string> Chords, bool Closes);

    /// <summary>«Куда здесь идёт гармония?»; null where fewer than two chords in a row have a name, or half of them have none.</summary>
    private ReadyAnswer? HarmonyAnswer(bool elsewhere)
    {
        DnaChord[] chords = [.. _reading.Map.Harmony.Where(chord => chord.Bar >= _from && chord.Bar <= _to)];
        int[] unnamed = [.. chords.Where(static chord => !chord.Clear).Select(static chord => chord.Bar)];
        Move[] moves = [.. ChordProgressions.Chains(_reading.Map, _from, _to).SelectMany(Moves)];
        if (moves.Length == 0 || unnamed.Length * 2 >= chords.Length)
        {
            return null;
        }

        string first = moves[0].Chords[0];
        string last = moves[^1].Chords[^1];
        int rounds = moves.Count(move => move.Closes && move.Chords[0] == first);
        string goes = rounds > 0 || first == last
            ? _words.T($"the harmony leaves {first} and comes back{(rounds > 1 ? $" {_words.Times(rounds)}" : "")}.", $"гармония уходит от {first} и возвращается{(rounds > 1 ? $" {_words.Times(rounds)}" : "")}.")
            : _words.T($"the harmony goes from {first} to {last}.", $"гармония идёт от {first} к {last}.");
        var rows = new AnswerRows([.. moves.Take(MostMoves).Select(move => Row(move, unnamed))], Chords: true);
        return new ReadyAnswer(Harmony, _words.T("Where does the harmony go here?", "Куда здесь идёт гармония?"), ReadyReading.Answer(
            _reading.Likely(goes),
            [
                rows,
                moves.Length > MostMoves ? _words.T($"The first {MostMoves} moves here.", $"Здесь первые {MostMoves} ходов.") : null,
                unnamed.Length > 0 ? BarText.Ended(_words.T($"Chords the app could not name: {_reading.Listed(unnamed)}", $"Аккорды без имени: {_reading.Listed(unnamed)}")) : null,
            ],
            elsewhere ? new AnswerAction(AnswerActionKind.Ask, _words.T("Where else in the piece", "Где ещё в пьесе"), null) { Question = SameHarmony } : null));
    }

    /// <summary>The move's bars and chords; with «→ ?» and its bar where the next chord has no name.</summary>
    private AnswerRow Row(Move move, int[] unnamed)
    {
        bool opens = unnamed.Contains(move.To + 1);
        return new AnswerRow(_reading.Bars(move.From, opens ? move.To + 1 : move.To), string.Join(" → ", move.Chords) + (opens ? " → ?" : ""));
    }

    /// <summary>
    /// The moves of a chain: one ends where it comes back to the chord it left, and the next starts from that chord; a chain that
    /// never comes back is told in stretches of <see cref="MostChords"/> chords.
    /// </summary>
    private static IEnumerable<Move> Moves(List<ChordProgressions.Link> chain)
    {
        int start = 0;
        while (start < chain.Count - 1)
        {
            int end = start + 1;
            while (end < chain.Count - 1 && end - start < MostChords - 1 && chain[end].Chord.Symbol != chain[start].Chord.Symbol)
            {
                end++;
            }

            bool closes = chain[end].Chord.Symbol == chain[start].Chord.Symbol;
            // A chord held over several bars ends one move in its first and starts the next in its last.
            int from = start == 0 ? chain[0].FirstBar : chain[start].LastBar;
            int to = end == chain.Count - 1 ? chain[end].LastBar : chain[end].FirstBar;
            yield return new Move(from, to, [.. chain[start..(end + 1)].Select(static link => link.Chord.Symbol)], closes);
            start = end;
        }
    }

    /// <summary>«Где эта музыка возвращается?»; null for a place whose melody is too short to look for, or that is most of the piece.</summary>
    private ReadyAnswer? ReturnsAnswer()
    {
        Note[] motif = [.. _reading.Melody.Where(note => _place.Contains(note.Span.Onset))];
        if (motif.Length < StructureAnalyzer.MinNotesForRecurrence || motif.Length * 2 > _reading.Melody.Length)
        {
            return null;
        }

        IReadOnlyList<Recurrence> found = StructureAnalyzer.Returns(_reading.Melody, motif, _reading.Piece.Meter);
        string what = _reading.Piece.OwnPhrases.Matching(_place) is { } own && (own.Part is { } part ? part.Name : own.Phrase.Name) is { } name
            ? _words.T($"the melody of “{name}”", $"мелодия «{name}»")
            : _words.T("this melody", "эта мелодия");
        Recurrence[] shown = [.. found.Take(ReadyReading.MostPlaces)];
        AnswerPlace[] places = [.. shown.Select(place => _reading.Bars(place.FirstBar, place.LastBar))];
        string lead = found.Count == 0
            ? _words.T($"{what} is heard nowhere else.", $"{what} больше нигде не звучит.")
            : _words.T($"{what} is heard {_reading.More(found.Count)}{Pitch(found)}.", $"{what} звучит {_reading.More(found.Count)}{Pitch(found)}.");
        int[] changed = [.. found.Where(static place => place.Changes > 0).Select(static place => place.FirstBar)];
        return new ReadyAnswer(Returns, _words.T("Where does this music come back?", "Где эта музыка возвращается?"), ReadyReading.Answer(
            _reading.Likely(lead),
            [
                places.Length > 0 ? new AnswerPlaces(places) : null,
                _reading.Cut(found.Count),
                changed.Length > 0 ? BarText.Ended(_words.T($"With some notes changed, from {_reading.Listed(changed)}", $"С изменёнными нотами, с тактов: {_reading.Listed(changed)}")) : null,
                _reading.Doubt((found.Count == 0 ? _reading.Melody : motif).Select(static note => note.Id).Concat(found.SelectMany(static place => place.NoteIds))),
            ],
            _reading.Hear(places)));
    }

    /// <summary>«, всегда на той же высоте»; «, из них 2 раза на другой высоте»; nothing for one place at another pitch but that it is.</summary>
    private string Pitch(IReadOnlyList<Recurrence> found)
    {
        int moved = found.Count(static place => place.Transposition != 0);
        return moved == 0 ? found.Count == 1 ? _words.T(", at the same pitch", ", на той же высоте") : _words.T(", always at the same pitch", ", всегда на той же высоте")
            : moved == found.Count ? _words.T(", at another pitch", ", на другой высоте")
            : _words.T($", {_words.Times(moved)} of them at another pitch", $", из них {_words.Times(moved)} на другой высоте");
    }

    /// <summary>«Где музыка здесь останавливается?»; asked only where the app read a stop, for it says nothing where it is not sure.</summary>
    private ReadyAnswer StopsAnswer(DnaCadence[] here, bool others)
    {
        string count = _words.Count(here.Length, "stop", "stops", "остановка", "остановки", "остановок");
        DnaCadence[] told = [.. here.Take(MostStops)];
        return new ReadyAnswer(Stops, _words.T("Where does the music stop here?", "Где музыка здесь останавливается?"), ReadyReading.Answer(
            _reading.Likely(_words.T($"there {(here.Length == 1 ? "is" : "are")} {count} here.", $"здесь {count}.")),
            [
                .. told.Select(Told),
                here.Length > told.Length ? _words.T($"The first {told.Length} here.", $"Здесь первые {told.Length}.") : null,
            ],
            [
                .. told.Select(stop => _reading.Hear(Heard(stop)) with { Label = _words.T($"Listen to the stop {_reading.In(stop.Bar, stop.Bar)}", $"Послушать остановку {_reading.In(stop.Bar, stop.Bar)}") }),
                others ? new AnswerAction(AnswerActionKind.Ask, _words.T("Where else such stops are", "Где ещё такие остановки"), null) { Question = OtherStops } : null,
            ]));
    }

    /// <summary>«В 4. мелодия замирает на ноте E, и музыка ждёт продолжения.»</summary>
    private string Told(DnaCadence stop)
    {
        string note = Name(stop.At);
        string where = Words.Capitalize(_reading.In(stop.Bar, stop.Bar));
        return stop.Kind == CloseKind.Full
            ? _words.T($"{where} the melody comes to the note {note}, and the music comes to rest: a full stop.", $"{where} мелодия приходит к ноте {note}, и музыка успокаивается: это полная остановка.")
            : _words.T($"{where} the melody pauses on the note {note}, and the music waits to go on.", $"{where} мелодия замирает на ноте {note}, и музыка ждёт продолжения.");
    }

    /// <summary>The melody's note at <paramref name="at"/>, spelt in the key there.</summary>
    private string Name(Tick at)
    {
        MusicalKey key = (_reading.Map.Keys.LastOrDefault(lane => lane.Span.Onset <= at) ?? _reading.Map.Keys[0]).Key;
        return key.Spell(_reading.Melody.Last(note => note.Span.Onset <= at).Pitch.MidiNumber, _words);
    }

    /// <summary>The stop with the bar that leads into it.</summary>
    private AnswerPlace Heard(DnaCadence stop) => _reading.Bars(Math.Max(_reading.Map.FirstBar, stop.Bar - 1), stop.Bar);

    /// <summary>«Где ещё такие остановки», from under the stops of the place.</summary>
    private ReadyAnswer OtherStopsAnswer(DnaCadence[] others)
    {
        int full = others.Count(static stop => stop.Kind == CloseKind.Full);
        string count = _words.Count(others.Length, "more stop", "more stops", "остановка", "остановки", "остановок");
        DnaCadence[] shown = [.. others.Take(ReadyReading.MostPlaces)];
        return new ReadyAnswer(OtherStops, _words.T("Where else are there such stops?", "Где ещё такие остановки?"), ReadyReading.Answer(
            _reading.Likely(_words.T($"the piece has {count}, {full} of them full.", $"в пьесе ещё {count}, из них полных: {full}.")),
            [new AnswerPlaces([.. shown.Select(stop => _reading.Bars(stop.Bar, stop.Bar))]), _reading.Cut(others.Length)],
            _reading.Hear([.. shown.Select(Heard)])))
        { Listed = false };
    }

    /// <summary>«Где ещё звучит эта гармония?», with «Ответа нет» where half the chords have no name (B-05); null where the place has no move.</summary>
    private ReadyAnswer? SameHarmonyAnswer()
    {
        OwnReading own = _reading.Piece.OwnReading;
        if (HarmonyReturns.Fact(_reading.Map, _reading.Piece.Notes, _from, _to, _reading.Piece.OwnPhrases, _words, own) is not { } fact)
        {
            return null;
        }

        string question = _words.T("Where else is this harmony heard?", "Где ещё звучит эта гармония?");
        if (fact.Certainty == FactCertainty.Uncertain)
        {
            return new ReadyAnswer(SameHarmony, question, ReadyReading.Answer(fact.Text, [_words.T("Looking by the few that have one would be a guess.", "Искать по обрывкам значило бы гадать.")]));
        }

        AnswerPlace[] places = [.. fact.Places.Select(Bars)];
        // The move is found by its steps, so in another key its chords are others than the point names.
        string[] moved = [.. fact.Places.Where(static place => place.InKey is not null).Select(place => $"{_reading.Run(Bars(place))} ({place.InKey})")];
        string others = string.Join(", ", moved);
        return new ReadyAnswer(SameHarmony, question, ReadyReading.Answer(
            _reading.Likely(fact.Text),
            [
                places.Length > 0 ? new AnswerPlaces(places) : null,
                moved.Length > 0 ? _words.T($"The same steps in another key, with other chords: {others}.", $"Те же ступени в другой тональности, другими аккордами: {others}.") : null,
            ],
            _reading.Hear(places)));

        AnswerPlace Bars(FactPlace place)
        {
            (int from, int to) = _reading.Piece.BarsOf(place.Span);
            return _reading.Bars(from, to);
        }
    }
}