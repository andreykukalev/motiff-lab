using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The harmony facts as sentences (S1-A3): the motion, the chords, the bass, the harmonic rhythm, the
/// voicing and the notes neighbouring chords share, written from the <see cref="Measures"/>. No reading of the notes
/// belongs here; the meter only names where a chord starts.
/// </summary>
internal static partial class HarmonyAnalyzer
{
    /// <summary>The steps of a progression a fact names, then "…".</summary>
    private const int MaxNamedSteps = 8;

    /// <summary>The chords a brief names by symbol, then "…".</summary>
    private const int MaxBriefChords = 6;

    /// <summary>"Am from bar 1", "E from bar 2, beat 3"; "Am с такта 1", "E с доли 3 такта 2".</summary>
    public static string From(Tick onset, MeterMap meter, Words words)
    {
        ArgumentNullException.ThrowIfNull(meter);
        MetricPosition position = meter.ToPosition(onset);
        return (position.Beat, position.BeatOffset) switch
        {
            (1, 0) => words.Say("analysis.harmony.fromBar", ("bar", position.Bar)),
            (_, 0) => words.Say("analysis.harmony.fromBarBeat", ("bar", position.Bar), ("beat", position.Beat)),
            _ => words.Say("analysis.harmony.fromBarAfterBeat", ("bar", position.Bar), ("beat", position.Beat)),
        };
    }

    /// <summary>"first inversion"; "секстаккорд", by the chord's size; null in root position.</summary>
    public static string? InversionName(ChordSpan chord, Words words)
    {
        ArgumentNullException.ThrowIfNull(chord);
        return (chord.Inversion, chord.Chord.IsSeventh) switch
        {
            (0, _) => null,
            (-1, _) => words.Say("analysis.harmony.overABassOutsideThe"),
            (1, false) => words.Say("analysis.harmony.firstInversion"),
            (2, false) => words.Say("analysis.harmony.secondInversion"),
            (1, true) => words.Say("analysis.harmony.firstInversionOfASeventh"),
            (2, true) => words.Say("analysis.harmony.secondInversionOfASeventh"),
            _ => words.Say("analysis.harmony.thirdInversion"),
        };
    }

    internal static string FunctionName(HarmonicFunction function, Words w) => function switch
    {
        HarmonicFunction.Tonic => w.Say("analysis.harmony.tonic"),
        HarmonicFunction.Subdominant => w.Say("analysis.harmony.subdominant"),
        HarmonicFunction.Dominant => w.Say("analysis.harmony.dominant"),
        _ => "",
    };

    /// <summary>The facts, in this order: the motion when the key is known, the chords, the bass when there is one, the rhythm, the voicing where a note sounds, and the shared notes when the chord changes.</summary>
    private static List<MotifFact> Facts(Measures measures, MeterMap meter, MusicalKey? key, Words w, bool keyFromNotes)
    {
        MusicalKey spelling = key ?? MusicalKey.CMajor;
        var facts = new List<MotifFact>();
        if (key is { } inKey && measures.Cadence is { } cadence)
        {
            facts.Add(MotionFact(measures.Steps, cadence, meter, inKey, w));
        }

        facts.Add(ChordsFact(measures.Chords, meter, spelling, w));
        if (measures.Bass.Count > 0)
        {
            facts.Add(BassFact(measures.Bass, measures.Moves, measures.Pedal, spelling, w));
        }

        facts.Add(RhythmFact(measures, meter, spelling, w));
        if (measures.Spreads.Count > 0)
        {
            facts.Add(VoicingFact(measures.Spreads, meter, spelling, w));
        }

        if (measures.Changes.Count > 0)
        {
            facts.Add(SharedFact(measures.Changes, meter, spelling, w));
        }

        // The bass and the voicing are measured on the notes, and so are the motion's steps in a key read from them; the
        // rest take the musician's word under their chords.
        string[] named = [.. measures.Chords.Where(static chord => chord.Own is not null).SelectMany(static chord => chord.NoteIds)];
        return named.Length == 0 ? facts : [.. facts.Select(fact => fact.Id is "harmony.bass" or "harmony.voicing" || (keyFromNotes && fact.Id == "harmony.motion") ? fact : fact with { Named = named })];
    }

    /// <summary>
    /// "Harmony: Am → E → Am, i → V → i (tonic → dominant → tonic). The dominant pulls to the tonic and
    /// resolves into it." Where the harmony goes, never that the music rests or stops there: the piece's stops are
    /// <see cref="PieceStops"/>' alone. The places are the chords, consecutive equal chords joined.
    /// </summary>
    private static MotifFact MotionFact(IReadOnlyList<Step> steps, Cadence cadence, MeterMap meter, MusicalKey key, Words w)
    {
        string more = steps.Count > MaxNamedSteps ? " → …" : "";
        Step[] named = [.. steps.Take(MaxNamedSteps)];
        string symbols = string.Join(" → ", named.Select(step => step.Symbol(key))) + more;
        string numerals = string.Join(" → ", named.Select(step => Numeral(step.Chord, key))) + more;
        bool anyFunction = named.Any(step => FunctionOf(step.Chord, key) != HarmonicFunction.None);
        string functions = string.Join(" → ", named.Select(step =>
            FunctionOf(step.Chord, key) is var function and not HarmonicFunction.None ? FunctionName(function, w) : Numeral(step.Chord, key))) + more;

        Step last = steps[^1];
        string lastNumeral = Numeral(last.Chord, key);
        string gives = cadence switch
        {
            Cadence.Static => w.Say("analysis.harmony.theHarmonyStandsStillThe"),
            Cadence.Authentic => w.Say("analysis.harmony.theDominantPullsToThe"),
            Cadence.Plagal => w.Say("analysis.harmony.theSubdominantGoesToThe"),
            Cadence.Half => w.Say("analysis.harmony.theDominantAtItsEnd"),
            Cadence.Deceptive => w.Say("analysis.harmony.theDominantPromisesTheTonic", ("lastNumeral", lastNumeral)),
            Cadence.Home => w.Say("analysis.harmony.itReturnsToTheTonic"),
            _ => w.Say("analysis.harmony.itEndsAwayFromThe", ("lastNumeral", lastNumeral)),
        };

        string progression = cadence == Cadence.Static
            ? w.Say("analysis.harmony.oneChordThroughout", ("symbols", symbols), ("numerals", numerals))
            : anyFunction ? $"{symbols}, {numerals} ({functions})" : $"{symbols}, {numerals}";
        string text = w.Say("analysis.harmony.harmony", ("progression", progression), ("gives", gives));
        // One chord throughout: the line says where the harmony stays, never that it goes (v1.12 review).
        string brief = cadence == Cadence.Static
            ? w.Say("analysis.harmony.theHarmonyStaysOn", ("numerals", numerals))
            : w.Say("analysis.harmony.theHarmonyGoes", ("numerals", numerals), ("gives", gives));
        string basis = w.Say("analysis.harmony.inferredFromTheChordsRead", ("key", key.NameIn(w)));
        return new MotifFact("harmony.motion", FactLens.Harmony, steps.Any(static step => step.Uncertain) ? FactCertainty.Uncertain : FactCertainty.Inferred, text, basis)
        {
            Brief = brief,
            Places = [.. steps.Select(step =>
            {
                string function = FunctionName(FunctionOf(step.Chord, key), w);
                string label = $"{step.Symbol(key)} ({Numeral(step.Chord, key)}{(function.Length > 0 ? $", {function}" : "")}), {From(step.Span.Onset, meter, w)}";
                return new FactPlace(label, step.Span, step.NoteIds);
            })],
        };
    }

    private static MotifFact ChordsFact(IReadOnlyList<ChordSpan> chords, MeterMap meter, MusicalKey spelling, Words w)
    {
        string[] named = [.. chords.Select(chord =>
        {
            string text = $"{chord.Symbol(spelling)} {From(chord.Span.Onset, meter, w)}";
            return InversionName(chord, w) is { } inversion ? $"{text} ({inversion})" : text;
        })];
        string list = string.Join(", ", named);
        bool read = chords.All(static chord => chord.Own is null);
        string text = w.Say("analysis.harmony.chordsReadFromTheNotes", ("chordsCount", chords.Count), ("read", read), ("list", list));
        ChordSpan[] doubtful = [.. chords.Where(static chord => chord.Alternatives.Count > 0)];
        string basis = w.Say("analysis.harmony.inferredThePitchesSoundingIn");
        if (doubtful.Length > 0)
        {
            string others = string.Join("; ", doubtful.Select(chord =>
                $"{chord.Symbol(spelling)} {From(chord.Span.Onset, meter, w)}: {string.Join(w.Say("analysis.harmony.or"), chord.Alternatives.Select(alternative => alternative.Symbol(spelling, chord.Bass.PitchClass)))}"));
            basis += w.Say("analysis.harmony.otherReadingsThatFitNearly", ("others", others));
        }

        FactCertainty certainty = chords.Any(static chord => chord.Confidence < ClearConfidence) ? FactCertainty.Uncertain : FactCertainty.Inferred;
        string symbols = string.Join(", ", chords.Take(MaxBriefChords).Select(chord => chord.Symbol(spelling))) + (chords.Count > MaxBriefChords ? " …" : "");
        return new MotifFact("harmony.chords", FactLens.Harmony, certainty, text, basis)
        {
            Brief = w.Say("analysis.harmony.chords", ("chordsCount", chords.Count), ("symbols", symbols)),
            Places = [.. chords.Select(chord => new FactPlace($"{chord.Symbol(spelling)}, {From(chord.Span.Onset, meter, w)}", chord.Span, chord.NoteIds))],
        };
    }

    private static MotifFact BassFact(IReadOnlyList<Note> bass, BassMoves moves, HeldBass? pedal, MusicalKey spelling, Words w)
    {
        string[] names = [.. bass.Take(MaxNamedBassNotes).Select(note => spelling.Spell(note.Pitch.MidiNumber, w))];
        string line = string.Join(" ", names) + (bass.Count > MaxNamedBassNotes ? " …" : "");
        string text = w.Say("analysis.harmony.theBassPlaysNotesLine", ("bassCount", bass.Count), ("line", line));
        string brief = w.Say("analysis.harmony.theBassPlaysNotes", ("bassCount", bass.Count));
        if (moves.Count > 0)
        {
            string[] kinds = [.. new[]
                {
                    (moves.Steps, w.Say("analysis.melody.steps", ("steps", moves.Steps))),
                    (moves.Leaps, w.Say("analysis.melody.leaps", ("leaps", moves.Leaps))),
                    (moves.Repeats, w.Say("analysis.harmony.repeatedNotes", ("repeats", moves.Repeats))),
                }
                .Where(static kind => kind.Item1 > 0)
                .Select(static kind => kind.Item2)];
            text += w.Say("analysis.harmony.itsMovesAre", ("movesCount", moves.Count), ("kinds", w.Joined(kinds)));
            brief += $", {w.Joined(kinds)}";
        }

        brief += ".";

        var places = new List<FactPlace> { FactPlace.Of(w.Say("analysis.harmony.theBassLine"), bass) };
        if (pedal is { } held)
        {
            string pitch = spelling.Spell(held.Notes[0].Pitch.MidiNumber, w);
            string inBars = w.InBars(held.FirstBar, held.LastBar);
            text += w.Say("analysis.harmony.itStaysOnTheNote", ("pitch", pitch), ("inBars", inBars), ("inBars2", Words.Capitalize(inBars)));
            brief += w.Say("analysis.harmony.itStaysOnTheNote", ("pitch", pitch), ("inBars", inBars), ("inBars2", Words.Capitalize(inBars)));
            places.Add(FactPlace.Of(w.Say("analysis.harmony.staysOnTheNote", ("pitch", pitch)), held.Notes));
        }

        return new MotifFact("harmony.bass", FactLens.Harmony, FactCertainty.Inferred, text, w.Say("analysis.harmony.inferredTheBassIsThe"))
        {
            Places = places,
            Brief = brief,
        };
    }

    private static MotifFact RhythmFact(Measures measures, MeterMap meter, MusicalKey spelling, Words w)
    {
        IReadOnlyList<ChordSpan> chords = measures.Chords;
        IReadOnlyList<ChordSpan> changed = [.. measures.Changes.Select(static change => change.To)];
        int bars = measures.Bars;
        int changes = changed.Count;
        int beats = measures.Beats;
        string rate = changes == 0
            ? ""
            : changes >= bars * beats ? w.Say("analysis.harmony.onEveryBeat")
            : changes * 2 >= bars * 3 ? w.Say("analysis.harmony.moreThanOnceABar")
            : changes * 4 >= bars * 3 ? w.Say("analysis.harmony.aboutOnceABar")
            : changes * 8 >= bars * 3 ? w.Say("analysis.harmony.aboutEvery2Bars")
            : w.Say("analysis.harmony.lessOftenThanEvery2");
        string barsText = w.Say("analysis.harmony.bars", ("bars", bars));
        string text = changes == 0
            ? w.Say("analysis.harmony.theHarmonyStaysOnOne", ("symbol", chords[0].Symbol(spelling)), ("barsText", barsText), ("bars", bars))
            : w.Say("analysis.harmony.theChordChangesTimesIn", ("changes", changes), ("barsText", barsText), ("rate", rate), ("bars", bars));
        return new MotifFact("harmony.rhythm", FactLens.Harmony, FactCertainty.Inferred, text, w.Say("analysis.harmony.inferredFromTheChordsReadFrom"))
        {
            Places = [.. changed.Select(chord => new FactPlace($"{chord.Symbol(spelling)}, {From(chord.Span.Onset, meter, w)}", chord.Span, chord.NoteIds))],
        };
    }

    private static MotifFact VoicingFact(IReadOnlyList<Spread> spreads, MeterMap meter, MusicalKey spelling, Words w)
    {
        var widest = spreads.OrderByDescending(static spread => spread.Size).First();
        var narrowest = spreads.OrderBy(static spread => spread.Size).First();
        int open = spreads.Count(static spread => spread.Size > 12);
        string Named(Spread spread) => $"{spread.Chord.Symbol(spelling)}, {From(spread.Chord.Span.Onset, meter, w)}";
        string text = spreads.Count == 1 || widest.Size == narrowest.Size
            ? w.Say(
                "analysis.harmony.fromBassToTopEvery", ("spreadsCount", spreads.Count), ("intervalBy", w.IntervalBy(widest.Size)), ("size", widest.Size > 12),
                ("intervalName", w.IntervalName(widest.Size)))
            : w.Say(
                "analysis.harmony.fromBassToTopThe", ("intervalBy", w.IntervalBy(narrowest.Size)), ("named", Named(narrowest)),
                ("intervalBy2", w.IntervalBy(widest.Size)), ("named2", Named(widest)), ("open", open), ("spreadsCount", spreads.Count),
                ("intervalName", w.IntervalName(narrowest.Size)), ("intervalName2", w.IntervalName(widest.Size)));
        return new MotifFact("harmony.voicing", FactLens.Harmony, FactCertainty.Inferred, text, w.Say("analysis.harmony.measuredFromTheLowestTo"))
        {
            Brief = spreads.Count == 1 || widest.Size == narrowest.Size
                ? null
                : (open == spreads.Count, spreads.Count) switch
                {
                    (true, 2) => w.Say("analysis.harmony.bothChordsAreOpenWider"),
                    (true, _) => w.Say("analysis.harmony.allChordsAreOpenWider", ("open", open)),
                    _ => w.Say("analysis.harmony.ofChordsAreOpenWider", ("open", open), ("spreadsCount", spreads.Count)),
                },
            Places = spreads.Count == 1 || widest.Size == narrowest.Size
                ? [FactPlace.Of(Named(widest), [widest.Low, widest.High])]
                : [FactPlace.Of(Named(widest), [widest.Low, widest.High]), FactPlace.Of(Named(narrowest), [narrowest.Low, narrowest.High])],
        };
    }

    private static MotifFact SharedFact(IReadOnlyList<Change> pairs, MeterMap meter, MusicalKey spelling, Words w)
    {
        Change[] sharing = [.. pairs.Where(static pair => pair.Shared.Length > 0)];
        string Pair(Change pair) =>
            $"{pair.From.Symbol(spelling)}–{pair.To.Symbol(spelling)}: {w.Joined([.. pair.Shared.Select(shared => spelling.Spell(shared + 60, w))])}";
        string text = sharing.Length == 0
            ? w.Say("analysis.harmony.neighbouringChordsShareNoNotes", ("pairsCount", pairs.Count))
            : w.Say("analysis.harmony.neighbouringChordsShareNotesAt", ("sharingCount", sharing.Length), ("pairsCount", pairs.Count), ("sharing", string.Join("; ", sharing.Select(Pair))));
        return new MotifFact("harmony.shared", FactLens.Harmony, FactCertainty.Inferred, text, w.Say("analysis.harmony.inferredFromTheChordsReadFromThe"))
        {
            Brief = (sharing.Length, pairs.Count) switch
            {
                (0, _) => null,
                (_, 1) => w.Say("analysis.harmony.theChordsOnEitherSide"),
                var (shared, all) when shared == all => w.Say("analysis.harmony.neighbouringChordsShareNotesAtEvery"),
                var (shared, all) => w.Say("analysis.harmony.neighbouringChordsShareNotesAtOf", ("shared", shared), ("all", all)),
            },
            Places = [.. sharing.Select(pair => new FactPlace(
                $"{Pair(pair)}, {From(pair.To.Span.Onset, meter, w)}",
                TickSpan.FromBounds(pair.From.Span.Onset, pair.To.Span.End),
                pair.NoteIds))],
        };
    }
}