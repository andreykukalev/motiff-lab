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
            ? _words.Say("assistant.placeAnswers.theHarmonyLeavesAndComes", ("first", first), ("rounds", rounds > 1), ("rounds2", rounds))
            : _words.Say("assistant.placeAnswers.theHarmonyGoesFromTo", ("first", first), ("last", last));
        var rows = new AnswerRows([.. moves.Take(MostMoves).Select(move => Row(move, unnamed))], Chords: true);
        return new ReadyAnswer(Harmony, _words.Say("assistant.placeAnswers.whereDoesTheHarmonyGo"), ReadyReading.Answer(
            _reading.Likely(goes),
            [
                rows,
                moves.Length > MostMoves ? _words.Say("assistant.placeAnswers.theFirstMovesHere", ("mostMoves", MostMoves)) : null,
                unnamed.Length > 0 ? BarText.Ended(_words.Say("assistant.placeAnswers.chordsTheAppCouldNot", ("unnamed", _reading.Listed(unnamed)))) : null,
            ],
            elsewhere ? new AnswerAction(AnswerActionKind.Ask, _words.Say("assistant.placeAnswers.whereElseInThePiece"), null) { Question = SameHarmony } : null));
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
            ? _words.Say("assistant.placeAnswers.theMelodyOf", ("name", name))
            : _words.Say("assistant.placeAnswers.thisMelody");
        Recurrence[] shown = [.. found.Take(ReadyReading.MostPlaces)];
        AnswerPlace[] places = [.. shown.Select(place => _reading.Bars(place.FirstBar, place.LastBar))];
        string lead = found.Count == 0
            ? _words.Say("assistant.placeAnswers.isHeardNowhereElse", ("what", what))
            : _words.Say("assistant.placeAnswers.isHeard", ("what", what), ("more", _reading.More(found.Count)), ("pitch", Pitch(found)));
        int[] changed = [.. found.Where(static place => place.Changes > 0).Select(static place => place.FirstBar)];
        return new ReadyAnswer(Returns, _words.Say("assistant.placeAnswers.whereDoesThisMusicCome"), ReadyReading.Answer(
            _reading.Likely(lead),
            [
                places.Length > 0 ? new AnswerPlaces(places) : null,
                _reading.Cut(found.Count),
                changed.Length > 0 ? BarText.Ended(_words.Say("assistant.placeAnswers.withSomeNotesChangedFrom", ("changed", _reading.Listed(changed)))) : null,
                _reading.Doubt((found.Count == 0 ? _reading.Melody : motif).Select(static note => note.Id).Concat(found.SelectMany(static place => place.NoteIds))),
            ],
            _reading.Hear(places)));
    }

    /// <summary>«, всегда на той же высоте»; «, из них 2 раза на другой высоте»; nothing for one place at another pitch but that it is.</summary>
    private string Pitch(IReadOnlyList<Recurrence> found)
    {
        int moved = found.Count(static place => place.Transposition != 0);
        return moved == 0 ? found.Count == 1 ? _words.Say("assistant.placeAnswers.atTheSamePitch") : _words.Say("assistant.placeAnswers.alwaysAtTheSamePitch")
            : moved == found.Count ? _words.Say("assistant.placeAnswers.atAnotherPitch")
            : _words.Say("assistant.placeAnswers.timesOfThemAtAnother", ("moved", moved));
    }

    /// <summary>«Где музыка здесь останавливается?»; asked only where the app read a stop, for it says nothing where it is not sure.</summary>
    private ReadyAnswer StopsAnswer(DnaCadence[] here, bool others)
    {
        string count = _words.Say("assistant.placeAnswers.stops", ("hereCount", here.Length));
        DnaCadence[] told = [.. here.Take(MostStops)];
        return new ReadyAnswer(Stops, _words.Say("assistant.placeAnswers.whereDoesTheMusicStop"), ReadyReading.Answer(
            _reading.Likely(_words.Say("assistant.placeAnswers.thereAreHere", ("hereCount", here.Length), ("count", count))),
            [
                .. told.Select(Told),
                here.Length > told.Length ? _words.Say("assistant.placeAnswers.theFirstHere", ("toldCount", told.Length)) : null,
            ],
            [
                .. told.Select(stop => _reading.Hear(Heard(stop)) with { Label = _words.Say("assistant.placeAnswers.listenToTheStop", ("in", _reading.In(stop.Bar, stop.Bar))) }),
                others ? new AnswerAction(AnswerActionKind.Ask, _words.Say("assistant.placeAnswers.whereElseSuchStopsAre"), null) { Question = OtherStops } : null,
            ]));
    }

    /// <summary>«В 4. мелодия замирает на ноте E, и музыка ждёт продолжения.»</summary>
    private string Told(DnaCadence stop)
    {
        string note = Name(stop.At);
        string where = Words.Capitalize(_reading.In(stop.Bar, stop.Bar));
        return stop.Kind == CloseKind.Full
            ? _words.Say("assistant.placeAnswers.theMelodyComesToThe", ("where", where), ("note", note))
            : _words.Say("assistant.placeAnswers.theMelodyPausesOnThe", ("where", where), ("note", note));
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
        string count = _words.Say("assistant.placeAnswers.moreStops", ("othersCount", others.Length));
        DnaCadence[] shown = [.. others.Take(ReadyReading.MostPlaces)];
        return new ReadyAnswer(OtherStops, _words.Say("assistant.placeAnswers.whereElseAreThereSuch"), ReadyReading.Answer(
            _reading.Likely(_words.Say("assistant.placeAnswers.thePieceHasOfThem", ("count", count), ("full", full))),
            [new AnswerPlaces([.. shown.Select(stop => _reading.Bars(stop.Bar, stop.Bar))]), _reading.Cut(others.Length)],
            _reading.Hear([.. shown.Select(Heard)])))
        { Listed = false };
    }

    /// <summary>«Где ещё звучит эта гармония?», with «Ответа нет» where half the chords of the place or the piece have no name (B-05). Such a one is not offered, for only what can be answered is; «Куда здесь идёт гармония?» still leads to it where the place's own chords have names; null where the place has no move.</summary>
    private ReadyAnswer? SameHarmonyAnswer()
    {
        OwnReading own = _reading.Piece.OwnReading;
        if (HarmonyReturns.Fact(_reading.Map, _reading.Piece.Notes, _from, _to, _reading.Piece.OwnPhrases, _words, own) is not { } fact)
        {
            return null;
        }

        string question = _words.Say("assistant.placeAnswers.whereElseIsThisHarmony");
        if (fact.Certainty == FactCertainty.Uncertain)
        {
            return new ReadyAnswer(SameHarmony, question, ReadyReading.Answer(fact.Text, [_words.Say("assistant.placeAnswers.lookingByTheFewThat")])) { Listed = false };
        }

        AnswerPlace[] places = [.. fact.Places.Select(Bars)];
        // The move is found by its steps, so in another key its chords are others than the point names.
        string[] moved = [.. fact.Places.Where(static place => place.InKey is not null).Select(place => $"{_reading.Run(Bars(place))} ({place.InKey})")];
        string others = string.Join(", ", moved);
        return new ReadyAnswer(SameHarmony, question, ReadyReading.Answer(
            _reading.Likely(fact.Text),
            [
                places.Length > 0 ? new AnswerPlaces(places) : null,
                moved.Length > 0 ? _words.Say("assistant.placeAnswers.theSameStepsInAnother", ("others", others)) : null,
            ],
            _reading.Hear(places)));

        AnswerPlace Bars(FactPlace place)
        {
            (int from, int to) = _reading.Piece.BarsOf(place.Span);
            return _reading.Bars(from, to);
        }
    }
}