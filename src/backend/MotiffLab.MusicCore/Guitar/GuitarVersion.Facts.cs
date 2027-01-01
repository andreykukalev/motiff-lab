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
                words.Say("guitar.guitarVersion.notesAreMovedByAnother", ("foldedCount", folded.Count), ("barList", BarList(folded, meter, words))),
                [FactPlace.Of(words.Say("guitar.guitarVersion.movedByAnOctave"), folded.Select(static note => note.Note))]));
        }

        if (Counts.ArpeggioBars.Count > 0)
        {
            facts.Add(new PlacedFact(
                "guitar.arpeggio",
                Words.Capitalize(words.Say("guitar.guitarVersion.theTopVoiceMovesThrough", ("inBars", InBars(Counts.ArpeggioBars, words)))),
                [FactPlace.Of(words.Say("guitar.guitarVersion.theTopVoice"), Melody.Notes.Where(note => Counts.ArpeggioBars.Contains(meter.BarAt(note.Note.Span.Onset).Number)).Select(static note => note.Note))]));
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
                words.Say("guitar.guitarVersion.notesAreOnTheString", ("notesCount", notes.Length), ("barList", BarList(notes, meter, words))),
                [FactPlace.Of(words.Say("guitar.guitarVersion.yourString"), notes.Select(static note => note.Note))]));
        }

        return facts;
    }

    private string MelodyText(Words words)
    {
        int count = Melody.Notes.Count;
        string octaves = (Melody.Shift / 12) switch
        {
            0 => words.Say("guitar.guitarVersion.asWritten"),
            1 => words.Say("guitar.guitarVersion.anOctaveHigherThanWritten"),
            -1 => words.Say("guitar.guitarVersion.anOctaveLowerThanWritten"),
            int shift => words.Say("guitar.guitarVersion.octavesHigherThanWritten", ("shift", Math.Abs(shift)), ("shiftUp", shift > 0)),
        };
        if (Melody.SingleLine)
        {
            return words.Say("guitar.guitarVersion.theMelodyIsThePieces", ("count", count), ("octaves", octaves));
        }

        bool hands = Melody.Notes.Any(static note => note.Note.Hand is not null);
        return words.Say("guitar.guitarVersion.theMelodyIsTheTop", ("hands", hands), ("count", count), ("octaves", octaves));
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
            words.Say("guitar.guitarVersion.theBassIsTheLowest", ("played", played)),
            []);
        var parts = new List<string>();
        if (Counts.BassUp > 0)
        {
            parts.Add(words.Say("guitar.guitarVersion.playedAnOctaveHigherTimes", ("bassUp", Counts.BassUp)));
        }

        if (Counts.BassLeftOut > 0)
        {
            parts.Add(words.Say("guitar.guitarVersion.leftOutTimes", ("bassLeftOut", Counts.BassLeftOut)));
        }

        if (Counts.BassCut > 0)
        {
            parts.Add(words.Say("guitar.guitarVersion.letGoEarlyTimes", ("bassCut", Counts.BassCut)));
        }

        if (parts.Count > 0)
        {
            Note[] moved = [.. Notes.Where(note => note.Line.Voice == GuitarVoice.Bass && Bass.Any(line => line.Id == note.Line.Id && (line.Pitch != note.Line.Pitch || line.Note.Span != note.Note.Span))).Select(static note => note.Note)];
            yield return new PlacedFact(
                "guitar.bassMoved",
                words.Say("guitar.guitarVersion.theBassIsWhereIt", ("parts", words.Joined(parts))),
                moved.Length == 0 ? [] : [FactPlace.Of(words.Say("guitar.guitarVersion.theBassMoved"), moved)]);
        }
    }

    private IEnumerable<PlacedFact> ChordFacts(MeterMap meter, Words words)
    {
        if (Request.Level == GuitarLevel.MelodyAndChords && Chords.Count > 0)
        {
            int easy = Chords.Count(static chord => chord.Shape.IsEasy);
            yield return new PlacedFact(
                "guitar.chords",
                words.Say("guitar.guitarVersion.chordsFoundFromTheNotes", ("chordsCount", Chords.Count), ("easy", easy)),
                []);
            GuitarChord[] simplified = [.. Chords.Where(static chord => chord.Simplified)];
            if (simplified.Length > 0)
            {
                int[] bars = [.. simplified.Select(chord => meter.BarAt(chord.Span.Onset).Number).Distinct()];
                yield return new PlacedFact(
                    "guitar.seventh",
                    Words.Capitalize(words.Say("guitar.guitarVersion.theSeventhIsLeftOut", ("inBars", InBars(bars, words)))),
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
                return words.Say("guitar.guitarVersion.noCapoOfChordsAre", ("easy", easy), ("chordsCount", Chords.Count));
            }

            int without = Chords.Count(static chord => ChordShapes.Of(chord.Chord).IsEasy);
            return words.Say("guitar.guitarVersion.capoOnFretOfChords", ("capo", Capo), ("easy", easy), ("chordsCount", Chords.Count), ("without", without));
        }

        return Capo == 0
            ? null
            : words.Say("guitar.guitarVersion.capoOnFretAsChosen", ("capo", Capo));
    }

    private IEnumerable<PlacedFact> HandFacts(MeterMap meter, Words words)
    {
        if (Counts.HighestAt is { } highest)
        {
            int bar = meter.BarAt(highest.Note.Span.Onset).Number;
            yield return new PlacedFact(
                "guitar.highest",
                words.Say("guitar.guitarVersion.theHighestFretIsIn", ("highestFret", Counts.HighestFret), ("bar", bar)),
                [FactPlace.Of(words.Bars(bar, bar), [highest.Note])]);
        }

        if (Counts.HardBars.Count > 0)
        {
            yield return new PlacedFact(
                "guitar.hard",
                words.Say("guitar.guitarVersion.hardForTheHandA", ("bars", words.Bars(BarNumbers(Counts.HardBars, words), Counts.HardBars.Count == 1))),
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
                words.Say("guitar.guitarVersion.theLeftHandStaysIn", ("lowest", lowest)),
                []);
        }

        int[] bars = [.. moves.Select(move => meter.BarAt(move.At).Number).Distinct()];
        return new PlacedFact(
            "guitar.positions",
            words.Say("guitar.guitarVersion.theLeftHandChangesPosition", ("movesCount", moves.Length), ("inBars", InBars(bars, words)), ("lowest", lowest), ("highest", highest)),
            [.. moves.Select(move => FactPlace.Of(
                words.Say("guitar.guitarVersion.positionAtFret", ("fret", move.Fret)),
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