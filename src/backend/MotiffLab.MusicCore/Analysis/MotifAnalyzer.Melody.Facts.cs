using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The melody facts as sentences (S1-A2), written from the measures of <c>MotifAnalyzer.Melody.cs</c>.
/// Nothing is measured here; the notes are read only to name the places a measure points at.
/// </summary>
internal static partial class MotifAnalyzer
{
    /// <summary>A list of intervals names at most this many, then says how many more there are.</summary>
    private const int MaxNamedIntervals = 12;

    /// <summary>How the line was read, the start of each melody fact's basis.</summary>
    private static string LineBasis(LineMeasure line, Words w) => LineBasis(line.TopNotes, w);

    /// <summary>How the line was read: the top line where notes sound together (<paramref name="topNotes"/>), else note by note; also «Куда идёт мелодия»'s (<see cref="LineContour"/>).</summary>
    internal static string LineBasis(bool topNotes, Words w) => topNotes
        ? w.Say("analysis.melody.notesSoundTogetherSoThe")
        : w.Say("analysis.melody.readFromTheNotesOne");

    private static MotifFact LineFact(LineMeasure measure, MusicalKey key, Words w)
    {
        Note[] line = measure.Line;
        string keyName = key.NameIn(w);
        string lineName = measure.TopNotes ? w.Say("analysis.melody.topLine") : w.Say("analysis.melody.melody");
        string count = w.Say("analysis.melody.notesInThe", ("lineCount", line.Length), ("lineName", lineName));
        return new MotifFact(
            "melody.line",
            FactLens.Melody,
            measure.Certainty,
            $"{count}: {string.Join(" ", line.Select(note => key.Spell(note.Pitch.MidiNumber, w)))}.",
            w.Say("analysis.melody.spelledFor", ("lineBasis", LineBasis(measure, w)), ("keyName", keyName)))
        {
            Places = [FactPlace.Of(measure.TopNotes ? w.Say("analysis.melody.theTopLine") : w.Say("analysis.melody.theMelody"), line)],
            Brief = $"{count}.",
        };
    }

    private static MotifFact IntervalsFact(LineMeasure line, StepMeasure steps, MusicalKey key, Words w)
    {
        string list = string.Join(" ", line.Intervals.Select(step => step > 0 ? $"+{step}" : step < 0 ? $"−{-step}" : "0"));
        string summary = IntervalsSummary(steps, w);
        return new MotifFact(
            "melody.intervals",
            FactLens.Melody,
            line.Certainty,
            w.Say("analysis.melody.intervalsInSemitones", ("list", list), ("summary", summary)),
            w.Say("analysis.melody.intervalsAreNamedByTheir", ("lineBasis", LineBasis(line, w))))
        {
            Places = LeapPlaces(line, steps, key, w),
            Brief = summary,
        };
    }

    /// <summary>The intervals counted, without the list: "7 steps, 10 leaps. Largest leap: a major 6th down."</summary>
    private static string IntervalsSummary(StepMeasure steps, Words w)
    {
        var summary = new List<string>();
        if (steps.Steps > 0)
        {
            summary.Add(w.Say("analysis.melody.steps", ("steps", steps.Steps)));
        }

        if (steps.Leaps > 0)
        {
            summary.Add(w.Say("analysis.melody.leaps", ("leaps", steps.Leaps)));
        }

        if (steps.Repeats > 0)
        {
            summary.Add(w.Say("analysis.melody.repeatedNotes", ("repeats", steps.Repeats)));
        }

        string text = Words.Capitalize(string.Join(", ", summary));
        if (steps.Leaps > 0)
        {
            int largest = steps.Largest;
            text += w.Say("analysis.melody.theLargestLeapIsUp", ("intervalBy", w.IntervalBy(largest)), ("largestUp", largest > 0), ("intervalName", w.IntervalName(largest)));
        }

        return text + ".";
    }

    /// <summary>Each place where the line makes its largest leap, the two notes of the leap; none when the line has no leap.</summary>
    private static FactPlace[] LeapPlaces(LineMeasure measure, StepMeasure steps, MusicalKey key, Words w)
    {
        if (steps.Leaps == 0)
        {
            return [];
        }

        Note[] line = measure.Line;
        return [.. Enumerable.Range(0, measure.Intervals.Length)
            .Where(i => measure.Intervals[i] == steps.Largest)
            .Select(i => FactPlace.Of(
                w.Say("analysis.melody.largestLeapTo", ("midiNumber", key.Spell(line[i].Pitch.MidiNumber, w)), ("midiNumber2", key.Spell(line[i + 1].Pitch.MidiNumber, w))),
                [line[i], line[i + 1]]))];
    }

    private static MotifFact ContourFact(LineMeasure line, ContourMeasure contour, MusicalKey key, Words w) =>
        new("melody.contour", FactLens.Melody, line.Certainty, ContourText(contour, w), LineBasis(line, w))
        {
            Places = ContourPlaces(line.Line, line.Contour, contour, key, w),
        };

    private static string ContourText(ContourMeasure contour, Words w)
    {
        IReadOnlyList<ContourStep> runs = contour.Runs;
        string shape = runs.Count switch
        {
            0 => w.Say("analysis.melody.staysOnOnePitch"),
            1 => runs[0] == ContourStep.Up ? w.Say("analysis.melody.rises") : w.Say("analysis.melody.falls"),
            <= 3 => w.Say("analysis.melody.moves", ("runs", string.Join(w.Say("analysis.melody.then"), runs.Select(step => step == ContourStep.Up ? w.Say("analysis.melody.up") : w.Say("analysis.melody.down"))))),
            _ => w.Say("analysis.melody.zigzagsTurningTimes", ("runsCount", runs.Count - 1)),
        };

        if (runs.Count == 0)
        {
            return $"{shape}.";
        }

        int net = contour.Net;
        string end = net == 0
            ? w.Say("analysis.melody.endsWhereItStarts")
            : w.Say("analysis.melody.endsHigherThanItStarts", ("intervalBy", w.IntervalBy(net)), ("netUp", net > 0));
        return $"{shape}; {end}.";
    }

    /// <summary>
    /// Where the contour starts, turns and ends: a turn is the note the line leaves in a new
    /// direction, a peak when it turns down and a low point when it turns up. None for one pitch.
    /// </summary>
    private static FactPlace[] ContourPlaces(Note[] line, ContourStep[] steps, ContourMeasure contour, MusicalKey key, Words w)
    {
        if (contour.Runs.Count == 0)
        {
            return [];
        }

        return
        [
            FactPlace.Of(w.Say("analysis.melody.start", ("midiNumber", key.Spell(line[0].Pitch.MidiNumber, w))), [line[0]]),
            .. contour.Turns.Select(i => FactPlace.Of(
                w.Say("analysis.melody.turn", ("peak", steps[i] == ContourStep.Down), ("note", key.Spell(line[i].Pitch.MidiNumber, w))),
                [line[i]])),
            FactPlace.Of(w.Say("analysis.melody.end", ("midiNumber", key.Spell(line[^1].Pitch.MidiNumber, w))), [line[^1]]),
        ];
    }

    private static MotifFact RangeFact(RegisterMeasure range, Note[] notes, MusicalKey key, Words w)
    {
        int span = range.High - range.Low;
        string text = span == 0
            ? w.Say("analysis.melody.theMotifStaysOnOne", ("low", key.Spell(range.Low, w)))
            : w.Say(
                "analysis.melody.theMotifSpansSemitonesFrom", ("intervalBy", w.IntervalBy(span)), ("span", span), ("low", key.Spell(range.Low, w)),
                ("high", key.Spell(range.High, w)), ("intervalName", w.IntervalName(span)));
        return new MotifFact("melody.range", FactLens.Melody, FactCertainty.Detected, text, w.Say("analysis.melody.measuredOverEveryNoteOf"))
        {
            Places = ExtremePlaces(notes, range, key, w),
        };
    }

    /// <summary>The lowest and the highest notes, each pitch as one place with every note on it; one place when every note has one pitch.</summary>
    internal static FactPlace[] ExtremePlaces(Note[] notes, RegisterMeasure range, MusicalKey key, Words w) => range.Low == range.High
        ? [FactPlace.Of(w.Say("analysis.melody.onePitch", ("low", key.Spell(range.Low, w))), notes)]
        :
        [
            FactPlace.Of(w.Say("analysis.melody.lowest", ("low", key.Spell(range.Low, w))), notes.Where(note => note.Pitch.MidiNumber == range.Low)),
            FactPlace.Of(w.Say("analysis.melody.highest", ("high", key.Spell(range.High, w))), notes.Where(note => note.Pitch.MidiNumber == range.High)),
        ];

    /// <param name="degrees">The scale degree of each note of the line, as <see cref="Degree"/> names it.</param>
    private static MotifFact DegreesFact(LineMeasure line, string[] degrees, KeyReading key, Words w)
    {
        string keyName = key.Key.NameIn(w);
        string basis = w.Say(
            "analysis.melody.countedFromTheTonicOf", ("keyName", keyName), ("isMinor", key.Key.Mode == KeyMode.Minor), ("own", key.Own),
            ("isDetected", key.Certainty == FactCertainty.Detected));

        // The notes outside the scale, which the degrees mark with ♯ or ♭.
        int[] outside = [.. Enumerable.Range(0, degrees.Length).Where(i => degrees[i].Length > 1)];
        string brief = outside.Length == 0
            ? w.Say("analysis.melody.everyNoteOfTheLine", ("keyName", keyName))
            : w.Say("analysis.melody.notesOutsideTheScaleOf", ("outsideCount", outside.Length), ("keyName", keyName));
        return new MotifFact(
            "melody.degrees",
            FactLens.Melody,
            Weaker(line.Certainty, key.Certainty),
            w.Say("analysis.melody.scaleDegreesIn", ("keyName", keyName), ("degrees", string.Join(" ", degrees))),
            basis)
        {
            Places = [.. outside.Select(i => FactPlace.Of(w.Say("analysis.melody.degree", ("midiNumber", key.Key.Spell(line.Line[i].Pitch.MidiNumber, w)), ("degrees", degrees[i])), [line.Line[i]]))],
            Brief = brief,
        };
    }

    private static MotifFact IntervalNamesFact(LineMeasure line, CommonSize? common, Words w)
    {
        int[] intervals = line.Intervals;
        string[] names = [.. intervals.Select(step => step == 0
            ? w.Say("analysis.melody.unison")
            : w.Say("analysis.melody.intervalUpOrDown", ("intervalName", w.IntervalName(step)), ("stepUp", step > 0)))];
        string text = w.Say("analysis.melody.intervalsByName", ("names", w.Listed(names, MaxNamedIntervals, ", ", " ")));
        string brief = w.Say("analysis.melody.intervalsNoSizeClearlyLeads", ("intervalsCount", intervals.Length));

        // The most common size, up or down, when one size clearly leads; its place is the notes of every interval of that size.
        FactPlace[] places = [];
        if (common is not null)
        {
            string name = common.Size == 0 ? w.Say("analysis.melody.repeatedNote") : w.IntervalName(common.Size);
            brief = w.Say(
                "analysis.melody.mostOftenANoteRepeats", ("noSize", common.Size == 0), ("by", w.IntervalBy(common.Size)), ("commonCount", common.Count),
                ("intervalsCount", intervals.Length), ("name", name));
            text += " " + brief;
            places = [FactPlace.Of(w.Say("analysis.melody.mostCommon", ("name", name)), common.Notes)];
        }

        return new MotifFact("melody.interval-names", FactLens.Melody, line.Certainty, text, w.Say("analysis.melody.namesGoBySizeIn", ("lineBasis", LineBasis(line, w))))
        {
            Places = places,
            Brief = brief,
        };
    }

    private static MotifFact RepeatedNotesFact(LineMeasure measure, RepeatMeasure repeats, MeterMap meter, MusicalKey key, Words w)
    {
        Note[] line = measure.Line;
        var places = new List<FactPlace>();
        foreach ((int start, int end) in repeats.Runs)
        {
            string run = w.Say(
                "analysis.melody.twiceFrom", ("midiNumber", key.Spell(line[start].Pitch.MidiNumber, w)), ("sameEnd", end - start == 2), ("end", end - start),
                ("place", Place(meter.ToPosition(line[start].Span.Onset), w)));
            places.Add(FactPlace.Of(run, line[start..end]));
        }

        int runs = places.Count;
        string text = runs == 0
            ? w.Say("analysis.melody.noNoteIsRepeatedStraight")
            : w.Say("analysis.melody.repeatedStraightAway", ("places", string.Join("; ", places.Select(place => place.Label))));
        string? brief = runs == 0
            ? null
            : w.Say("analysis.melody.notesAreRepeatedStraightAway", ("runs", runs));

        if (repeats.MostOften is { } most)
        {
            text += w.Say("analysis.melody.soundsMostOftenOfNotes", ("key", key.Spell(most.Key, w)), ("mostCount", most.Count()), ("lineCount", line.Length));
            places.Add(FactPlace.Of(w.Say("analysis.melody.mostOften", ("key", key.Spell(most.Key, w))), most));
        }

        return new MotifFact("melody.repeated-notes", FactLens.Melody, measure.Certainty, text, LineBasis(measure, w))
        {
            Places = places,
            Brief = brief,
        };
    }

    /// <summary>
    /// Melody notes that sound over lower notes, struck with them or over notes still held, and those
    /// whose pitch class a lower note shares: such a note is both a melody note and a note of the chord
    /// under it, so the ear can take it either way.
    /// </summary>
    private static MotifFact SoundingWithFact(OverMeasure measure, MusicalKey key, Words w)
    {
        // The melody notes the text names, each with the lower notes that share its pitch class.
        FactPlace[] places = [.. measure.Shared.Select(entry => FactPlace.Of(
            w.Say(
                "analysis.melody.with", ("midiNumber", key.Spell(entry.Note.Pitch.MidiNumber, w)),
                ("doubled", string.Join(", ", entry.Doubled.Select(other => key.Spell(other.Pitch.MidiNumber, w))))),
            [entry.Note, .. entry.Doubled]))];
        int over = measure.Struck + measure.Held;
        string text = w.Say("analysis.melody.everyMelodyNoteSoundsOn");
        string? brief = null;
        if (over > 0)
        {
            (text, brief) = OverText(measure, [.. places.Select(place => place.Label)], w);
        }

        return new MotifFact(
            "melody.over-chords",
            FactLens.Melody,
            FactCertainty.Inferred,
            text,
            w.Say("analysis.melody.theMelodyIsTheInferred"))
        {
            Places = places,
            Brief = brief,
        };
    }

    /// <summary>The text and brief of the over-chords fact when some melody note sounds over lower notes.</summary>
    /// <param name="shared">The label of each melody note whose pitch class a lower note shares.</param>
    private static (string Text, string Brief) OverText(OverMeasure measure, string[] shared, Words w)
    {
        int melody = measure.Melody;
        int over = measure.Struck + measure.Held;
        string[] how =
        [
            .. measure.Struck > 0 ? [w.Say("analysis.melody.struckTogetherWithThem", ("struck", measure.Struck))] : Array.Empty<string>(),
            .. measure.Held > 0 ? [w.Say("analysis.melody.overNotesStillHeld", ("held", measure.Held))] : Array.Empty<string>(),
        ];
        string brief = w.Say("analysis.melody.ofMelodyNotesSoundOver", ("over", over), ("melody", melody));
        string also = shared.Length == 0
            ? w.Say("analysis.melody.noneSharesItsPitchClass")
            : w.Say("analysis.melody.shareTheirPitchClassWith", ("sharedCount", shared.Length), ("shared", w.Listed(shared, MaxNamedIntervals, ", ", " ")));
        return ($"{brief}: {string.Join(", ", how)}. {also}", $"{brief}.");
    }

    private static MotifFact PhraseFact(PhraseMeasure measure, Note[] notes, MeterMap meter, Words w)
    {
        Tick[] inside = measure.Inside;
        string? brief = inside.Length == 0
            ? null
            : w.Say("analysis.melody.phraseBoundariesInsideTheMotif", ("insideCount", inside.Length));
        string text = brief is null
            ? w.Say("analysis.melody.noPhraseBoundaryFallsInside")
            : $"{brief[..^1]}: {string.Join("; ", inside.Select(at => w.Say("analysis.melody.at", ("place", Place(meter.ToPosition(at), w)))))}.";
        if (measure.AtStart)
        {
            text += w.Say("analysis.melody.itStartsWhereAPhrase");
        }

        string basis = w.Say("analysis.melody.theBoundariesAreThoseOf");
        FactPlace[] places = [.. inside.Select(at => BoundaryPlace(w.Say("analysis.melody.phraseBoundary", ("place", Place(meter.ToPosition(at), w))), at, notes))];
        return new MotifFact("melody.phrases", FactLens.Melody, FactCertainty.Detected, text, basis)
        {
            Places = measure.AtStart ? [.. places, BoundaryPlace(w.Say("analysis.melody.phraseStart"), notes[0].Span.Onset, notes)] : places,
            Brief = brief,
        };
    }

    /// <summary>
    /// A boundary as the notes of the motif that start a phrase there, or, when none of them starts
    /// exactly there, the stretch from the boundary to the motif's next onset.
    /// </summary>
    private static FactPlace BoundaryPlace(string label, Tick at, Note[] notes)
    {
        Note[] starting = [.. notes.Where(note => note.Span.Onset == at)];
        return starting.Length > 0
            ? FactPlace.Of(label, starting)
            : new FactPlace(label, TickSpan.FromBounds(at, notes.Where(note => note.Span.Onset > at).Min(note => note.Span.Onset)), []);
    }
}