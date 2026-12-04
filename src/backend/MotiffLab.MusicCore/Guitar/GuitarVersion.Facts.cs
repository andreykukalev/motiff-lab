using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>The facts of a guitar version, in Russian or English: what the engine did, never more than the version shows.</summary>
internal sealed partial record GuitarVersion
{
    /// <summary>The most bars a fact names one by one.</summary>
    private const int NamedBars = 6;

    /// <summary>The facts in the order Insights shows them: the melody, its octaves, the bass, the chords and capo, then the hand.</summary>
    /// <param name="fingering">The left hand's fingers shown (version 1.10): with them, where the hand moves (<c>guitar.positions</c>).</param>
    public IReadOnlyList<PlacedFact> Facts(MeterMap meter, Words words, GuitarFingering? fingering = null)
    {
        ArgumentNullException.ThrowIfNull(meter);
        var facts = new List<PlacedFact>();
        if (Melody.Notes.Count == 0)
        {
            return facts;
        }

        facts.Add(new PlacedFact("guitar.melody", MelodyText(words), []));
        if (Melody.Folded is { Count: > 0 } folded)
        {
            facts.Add(new PlacedFact(
                "guitar.folded",
                words.T(
                    $"{words.Count(folded.Count, "note is", "notes are", "нота перенесена", "ноты перенесены", "нот перенесены")} moved by another octave on their own to stay on the guitar: {BarList(folded, meter, words)}.",
                    $"{words.Count(folded.Count, "note is", "notes are", "нота перенесена", "ноты перенесены", "нот перенесены")} на октаву поодиночке, чтобы остаться в диапазоне гитары: {BarList(folded, meter, words)}."),
                [FactPlace.Of(words.T("moved by an octave", "перенесены на октаву"), folded.Select(static note => note.Note))]));
        }

        if (Counts.ArpeggioBars.Count > 0)
        {
            facts.Add(new PlacedFact(
                "guitar.arpeggio",
                Words.Capitalize(words.T(
                    $"{InBars(Counts.ArpeggioBars, words)} the top voice moves through the notes of the chord: the melody may lie inside it.",
                    $"{InBars(Counts.ArpeggioBars, words)} верхний голос идёт по звукам аккорда: мелодия может быть внутри.")),
                [FactPlace.Of(words.T("the top voice", "верхний голос"), Melody.Notes.Where(note => Counts.ArpeggioBars.Contains(meter.BarAt(note.Note.Span.Onset).Number)).Select(static note => note.Note))]));
        }

        facts.AddRange(BassFacts(meter, words));
        facts.AddRange(ChordFacts(meter, words));
        facts.AddRange(HandFacts(meter, words));
        if (fingering is { Positions.Count: > 0 })
        {
            facts.Add(PositionsFact(fingering.Positions, meter, words));
        }

        if (Chosen is { Count: > 0 } chosen)
        {
            GuitarNote[] notes = [.. Notes.Where(note => chosen.Contains(note.Note.Id)).Select(static note => note.Line)];
            facts.Add(new PlacedFact(
                "guitar.chosen",
                words.T(
                    $"{words.Count(notes.Length, "note is", "notes are", "нота", "ноты", "нот")} on the string you chose: {BarList(notes, meter, words)}.",
                    $"На струне, которую выбрали вы: {words.Count(notes.Length, "note is", "notes are", "нота", "ноты", "нот")}, {BarList(notes, meter, words)}."),
                [FactPlace.Of(words.T("your string", "ваша струна"), notes.Select(static note => note.Note))]));
        }

        return facts;
    }

    private string MelodyText(Words words)
    {
        int count = Melody.Notes.Count;
        string octaves = (Melody.Shift / 12) switch
        {
            0 => words.T("as written", "как написано"),
            1 => words.T("an octave higher than written", "на октаву выше написанного"),
            -1 => words.T("an octave lower than written", "на октаву ниже написанного"),
            int shift => words.T(
                $"{Math.Abs(shift)} octaves {(shift > 0 ? "higher" : "lower")} than written",
                $"на {Math.Abs(shift)} {Words.RussianForm(Math.Abs(shift), "октаву", "октавы", "октав")} {(shift > 0 ? "выше" : "ниже")} написанного"),
        };
        if (Melody.SingleLine)
        {
            return words.T(
                $"The melody is the piece's own line: {words.Count(count, "note", "notes", "нота", "ноты", "нот")}, {octaves}.",
                $"Мелодия — сама линия пьесы: {words.Count(count, "note", "notes", "нота", "ноты", "нот")}, {octaves}.");
        }

        bool hands = Melody.Notes.Any(static note => note.Note.Hand is not null);
        return words.T(
            $"The melody is the top voice{(hands ? " of the right hand" : "")}: {words.Count(count, "note", "notes", "нота", "ноты", "нот")}, {octaves}.",
            $"Мелодия — верхний голос{(hands ? " правой руки" : "")}: {words.Count(count, "note", "notes", "нота", "ноты", "нот")}, {octaves}.");
    }

    private IEnumerable<PlacedFact> BassFacts(MeterMap meter, Words words)
    {
        if (Request.Level != GuitarLevel.MelodyAndBass)
        {
            yield break;
        }

        int played = Notes.Count(static note => note.Line.Voice == GuitarVoice.Bass);
        yield return new PlacedFact(
            "guitar.bass",
            words.T(
                $"The bass is the lowest note outside the melody struck in the first beat of each chord in each bar: {words.Count(played, "note", "notes", "нота", "ноты", "нот")}, in the guitar's lowest octave.",
                $"Бас — нижняя нота вне мелодии, взятая в первую долю каждого аккорда в такте: {words.Count(played, "note", "notes", "нота", "ноты", "нот")}, в нижней октаве гитары."),
            []);
        var parts = new List<string>();
        if (Counts.BassUp > 0)
        {
            parts.Add(words.T($"played an octave higher {words.Times(Counts.BassUp)}", $"сыгран на октаву выше {words.Times(Counts.BassUp)}"));
        }

        if (Counts.BassLeftOut > 0)
        {
            parts.Add(words.T($"left out {words.Times(Counts.BassLeftOut)}", $"убран {words.Times(Counts.BassLeftOut)}"));
        }

        if (Counts.BassCut > 0)
        {
            parts.Add(words.T($"let go early {words.Times(Counts.BassCut)}", $"отпущен раньше {words.Times(Counts.BassCut)}"));
        }

        if (parts.Count > 0)
        {
            Note[] moved = [.. Notes.Where(note => note.Line.Voice == GuitarVoice.Bass && Bass.Any(line => line.Id == note.Line.Id && (line.Pitch != note.Line.Pitch || line.Note.Span != note.Note.Span))).Select(static note => note.Note)];
            yield return new PlacedFact(
                "guitar.bassMoved",
                words.T(
                    $"The bass is {words.Joined(parts)}, where it does not fit the hand with the melody.",
                    $"Бас {words.Joined(parts)}: там он не помещается в руку вместе с мелодией."),
                moved.Length == 0 ? [] : [FactPlace.Of(words.T("the bass moved", "бас изменён"), moved)]);
        }
    }

    private IEnumerable<PlacedFact> ChordFacts(MeterMap meter, Words words)
    {
        if (Request.Level == GuitarLevel.MelodyAndChords && Chords.Count > 0)
        {
            int easy = Chords.Count(static chord => chord.Shape.IsEasy);
            yield return new PlacedFact(
                "guitar.chords",
                words.T(
                    $"{words.Count(Chords.Count, "chord", "chords", "аккорд", "аккорда", "аккордов")} found from the notes, {easy} of them easy open shapes.",
                    $"По нотам найдено аккордов: {Chords.Count}, из них простых открытых форм: {easy}."),
                []);
            GuitarChord[] simplified = [.. Chords.Where(static chord => chord.Simplified)];
            if (simplified.Length > 0)
            {
                int[] bars = [.. simplified.Select(chord => meter.BarAt(chord.Span.Onset).Number).Distinct()];
                yield return new PlacedFact(
                    "guitar.seventh",
                    Words.Capitalize(words.T(
                        $"{InBars(bars, words)} the seventh is left out of the chord: only short passing and neighbour notes carry it.",
                        $"{InBars(bars, words)} септима не взята в аккорд: её несут только короткие проходящие и вспомогательные ноты.")),
                    []);
            }
        }

        if (CapoText(words) is { } capo)
        {
            yield return new PlacedFact("guitar.capo", capo, []);
        }
    }

    /// <summary>Why the capo is where it is: chosen by the search (how many chords it makes easy) or asked for; null for no capo at a level without chords.</summary>
    private string? CapoText(Words words)
    {
        int easy = Chords.Count(static chord => chord.Shape.IsEasy);
        if (Request.Capo is null && Request.Level == GuitarLevel.MelodyAndChords && Chords.Count > 0)
        {
            if (Capo == 0)
            {
                return words.T($"No capo: {easy} of {Chords.Count} chords are easy open shapes as written.", $"Каподастр не нужен: {easy} из {Chords.Count} аккордов — простые открытые формы.");
            }

            int without = Chords.Count(static chord => ChordShapes.Of(chord.Chord).IsEasy);
            return words.T(
                $"Capo on fret {Capo}: {easy} of {Chords.Count} chords are easy open shapes, {without} without a capo.",
                $"Каподастр на {Capo} ладу: {easy} из {Chords.Count} аккордов — простые открытые формы, без каподастра {without}.");
        }

        return Capo == 0
            ? null
            : words.T($"Capo on fret {Capo}, as chosen: the frets count from the capo.", $"Каподастр на {Capo} ладу, как выбрано: лады считаются от него.");
    }

    private IEnumerable<PlacedFact> HandFacts(MeterMap meter, Words words)
    {
        if (Counts.HighestAt is { } highest)
        {
            int bar = meter.BarAt(highest.Note.Span.Onset).Number;
            yield return new PlacedFact(
                "guitar.highest",
                words.T($"The highest fret is {Counts.HighestFret}, in bar {bar}.", $"Самый высокий лад — {Counts.HighestFret}, в такте {bar}."),
                [FactPlace.Of(words.Bars(bar, bar), [highest.Note])]);
        }

        if (Counts.HardBars.Count > 0)
        {
            yield return new PlacedFact(
                "guitar.hard",
                words.T(
                    $"Hard for the hand: {words.Bars(BarNumbers(Counts.HardBars, words), Counts.HardBars.Count == 1)} (a stretch of four frets, or a jump of the hand within a beat).",
                    $"Неудобно руке: {words.Bars(BarNumbers(Counts.HardBars, words), Counts.HardBars.Count == 1)} (растяжка на четыре лада или скачок руки за долю)."),
                [.. Counts.HardBars.Select(bar => new FactPlace(words.Bars(bar, bar), BarSpan(meter, bar), [.. Notes.Where(note => meter.BarAt(note.Note.Span.Onset).Number == bar).Select(static note => note.Note.Id)]))]);
        }
    }

    /// <summary>
    /// Where the left hand plays (version 1.10, <see cref="GuitarFingering"/>): the frets its first finger rests at and the
    /// bars where it moves to another position, each move a place with the notes struck there.
    /// </summary>
    private PlacedFact PositionsFact(IReadOnlyList<HandPosition> positions, MeterMap meter, Words words)
    {
        int lowest = positions.Min(static position => position.Fret);
        int highest = positions.Max(static position => position.Fret);
        HandPosition[] moves = [.. positions.Skip(1)];
        if (moves.Length == 0)
        {
            return new PlacedFact(
                "guitar.positions",
                words.T($"The left hand stays in one position, its first finger at fret {lowest}.", $"Левая рука не меняет позицию: первый палец на {lowest} ладу."),
                []);
        }

        int[] bars = [.. moves.Select(move => meter.BarAt(move.At).Number).Distinct()];
        return new PlacedFact(
            "guitar.positions",
            words.T(
                $"The left hand changes position {words.Times(moves.Length)} {InBars(bars, words)}; its first finger rests from fret {lowest} to fret {highest}.",
                $"Левая рука меняет позицию {words.Times(moves.Length)} {InBars(bars, words)}; первый палец — от {lowest} до {highest} лада."),
            [.. moves.Select(move => FactPlace.Of(
                words.T($"position at fret {move.Fret}", $"позиция на {move.Fret} ладу"),
                Notes.Where(note => note.Note.Span.Onset == move.At).Select(static note => note.Note)))]);
    }

    /// <summary>"bars 34–36 and 40"; "такты 34–36 и 40": the bars the notes start in.</summary>
    private static string BarList(IEnumerable<GuitarNote> notes, MeterMap meter, Words words)
    {
        int[] bars = [.. notes.Select(note => meter.BarAt(note.Note.Span.Onset).Number).Distinct().Order()];
        return words.Bars(BarNumbers(bars, words), bars.Length == 1);
    }

    /// <summary>"in bars 34–36 and 40"; "в тактах 34–36 и 40".</summary>
    private static string InBars(IReadOnlyList<int> bars, Words words) => words.InBars(BarNumbers(bars, words), bars.Count == 1);

    /// <summary>"34–36, 40 and 2 more": the runs of bars, cut after <see cref="NamedBars"/>.</summary>
    private static string BarNumbers(IReadOnlyList<int> bars, Words words) => words.BarRuns(bars, NamedBars);

    private static TickSpan BarSpan(MeterMap meter, int bar) => meter.GetBar(bar).Span;
}