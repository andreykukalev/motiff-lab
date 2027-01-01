using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The structure facts as sentences (S1-A4): the recurrences, the phrases and the new material,
/// written only from the <see cref="Measures"/>. No notes, meter or search belong here; what a sentence needs that the
/// measures do not hold is measured in <c>StructureAnalyzer.cs</c>.
/// </summary>
internal static partial class StructureAnalyzer
{
    /// <summary>A list in a fact names at most this many places, then says how many more there are.</summary>
    private const int MaxListed = 6;

    /// <summary>The facts, in this order: the recurrences; the phrases, when the musician has set any; the new material, when a bar has notes.</summary>
    private static List<MotifFact> Facts(Measures measures, Words w)
    {
        bool inferred = measures.Chords || measures.HandInferred;
        string lineBasis = w.Say("analysis.structure.theHandIsInferredSo", ("handInferred", measures.HandInferred), ("chords", measures.Chords));
        var facts = new List<MotifFact>
        {
            RecurrenceFact(measures, inferred, lineBasis, w),
        };
        if (measures.Phrases.Count > 0)
        {
            facts.Add(PhraseFact(measures.Phrases, measures.MotifStart, w));
        }

        if (measures.BarsWithNotes > 0)
        {
            facts.Add(NewMaterialFact(measures, inferred, lineBasis, w));
        }

        return facts;
    }

    private static MotifFact RecurrenceFact(Measures measures, bool inferred, string lineBasis, Words w)
    {
        IReadOnlyList<Recurrence> recurrences = measures.Recurrences;
        string rule = w.Say("analysis.structure.aRecurrenceHasTheSame", ("minNotesForChanged", MinNotesForChanged));
        FactCertainty certainty = inferred ? FactCertainty.Inferred : FactCertainty.Detected;
        if (measures.MotifNotes < MinNotesForRecurrence)
        {
            return new MotifFact(
                "structure.recurrences",
                FactLens.Structure,
                certainty,
                w.Say("analysis.structure.withNotesInItsLine", ("motifNotes", measures.MotifNotes), ("minNotesForRecurrence", MinNotesForRecurrence)),
                lineBasis + rule);
        }

        if (recurrences.Count == 0)
        {
            return new MotifFact("structure.recurrences", FactLens.Structure, certainty, w.Say("analysis.structure.theMotifIsNotHeard"), lineBasis + rule)
            { OfWholePiece = true };
        }

        // "in bar 2 at the same pitch", "in bar 4 a perfect 4th higher": the same words for the pitch as the count before them.
        string[] bars = [.. recurrences.Select(recurrence => w.InBars(recurrence.FirstBar, recurrence.LastBar))];
        string[] places = [.. recurrences.Select((recurrence, i) => w.Say(
            "analysis.structure.atTheSamePitchChanged", ("bars", bars[i]), ("noTransposition", recurrence.Transposition == 0),
            ("intervalBy", w.IntervalBy(recurrence.Transposition)), ("transpositionUp", recurrence.Transposition > 0), ("changesUp", recurrence.Changes > 0)))];
        int exact = recurrences.Count(recurrence => recurrence.IsExact);
        string heard = HeardAgain(recurrences.Count, exact, recurrences.Count(static recurrence => recurrence.Changes > 0), w);

        // When the count says «always at the same pitch», the sentence after it names the bars alone.
        string[] listed = exact == recurrences.Count ? bars : places;
        string list = listed.Length <= MaxListed
            ? w.Joined(listed)
            : w.Say("analysis.structure.andMoreTimes", ("listed", string.Join(", ", listed.Take(MaxListed))), ("listedCount", listed.Length - MaxListed));
        string text = w.Say("analysis.structure.itComes", ("heard", heard), ("list", list));

        Recurrence? earlier = recurrences.FirstOrDefault(recurrence => recurrence.Span.Onset < measures.MotifStart);
        if (earlier is not null)
        {
            text += w.Say("analysis.structure.itIsFirstHeard", ("inBars", w.InBars(earlier.FirstBar, earlier.LastBar)));
        }

        // Every recurrence is a place, the text's list cut or not; the motif itself is the selection.
        return new MotifFact("structure.recurrences", FactLens.Structure, certainty, text, lineBasis + rule)
        {
            Brief = $"{heard}.",
            Places = [.. recurrences.Select((recurrence, i) => new FactPlace(places[i], recurrence.Span, recurrence.NoteIds))],
        };
    }

    /// <summary>
    /// "The motif is heard 3 more times, always at the same pitch"; "Мотив звучит ещё 3 раза: 2 — на той же высоте, 1 — на
    /// другой", and how often changed: how the motif comes elsewhere, in plain words from the counts alone (v1.12).
    /// </summary>
    private static string HeardAgain(int count, int exact, int changed, Words w)
    {
        string pitch = changed > 0
            ? ": " + w.Joined([.. new[]
            {
                exact > 0 ? w.Say("analysis.structure.exactAtTheSamePitch", ("exact", exact)) : null,
                count > exact + changed ? w.Say("analysis.structure.atAnother", ("count", count - exact - changed)) : null,
                w.Say("analysis.structure.changed", ("changed", changed)),
            }.OfType<string>()])
            : exact == count
            ? count == 1 ? w.Say("analysis.structure.atTheSamePitch") : w.Say("analysis.structure.alwaysAtTheSamePitch")
            : exact == 0
                ? count == 1 ? w.Say("analysis.structure.atAnotherPitch") : w.Say("analysis.structure.alwaysAtAnotherPitch")
                : w.Say("analysis.structure.atTheSamePitchAt", ("exact", exact), ("count", count - exact));
        return w.Say("analysis.structure.heardAgain", ("count", count), ("pitch", pitch));
    }

    /// <summary>The musician's phrases with their bars, and the phrase the motif starts in, when it starts in one.</summary>
    private static MotifFact PhraseFact(IReadOnlyList<PhraseSpan> spans, Tick motifStart, Words w)
    {
        string basis = w.Say("analysis.structure.thePhrasesAreTheOnes");
        PhraseSpan? containing = spans.FirstOrDefault(span => span.Span.Contains(motifStart));
        string barCounts = w.Joined(spans.Select(span => span.BarCount.ToString(CultureInfo.InvariantCulture)).ToList());
        string count = w.Say("analysis.structure.phrases", ("spansCount", spans.Count));
        string text = w.Say(
            "analysis.structure.bars", ("count", count), ("toList", w.Listed(spans.Select(span => w.Bars(span.FirstBar, span.LastBar)).ToList(), MaxListed, ", ", " ")),
            ("barCounts", barCounts), ("barCount", spans[^1].BarCount));
        string starts = containing is null
            ? w.Say("analysis.structure.theMotifStartsOutsideThem")
            : w.Say("analysis.structure.theMotifStartsInPhrase", ("number", containing.Number));

        // Every phrase is a place, a stretch of time from its boundary to the next.
        return new MotifFact("structure.phrases", FactLens.Structure, FactCertainty.Detected, $"{text} {char.ToUpper(starts[0], CultureInfo.InvariantCulture)}{starts[1..]}.", basis)
        {
            Brief = $"{count}; {starts}.",
            Places = [.. spans.Select(span => new FactPlace(w.Say("analysis.structure.phrase", ("number", span.Number), ("bars", w.Bars(span.FirstBar, span.LastBar))), span.Span, []))],
        };
    }
    private static MotifFact NewMaterialFact(Measures measures, bool inferred, string lineBasis, Words w)
    {
        IReadOnlyList<int> newBars = measures.NewBars;
        int barsWithNotes = measures.BarsWithNotes;
        int repeated = barsWithNotes - newBars.Count;
        string text = repeated == 0
            ? w.Say("analysis.structure.everyBarWithNotesBrings", ("barsWithNotes", barsWithNotes))
            : w.Say("analysis.structure.newMaterialTheOtherBars", ("inBarList", InBarList(newBars, w)), ("repeated", repeated));

        // Every run of new bars is a place: the bars, with the line notes that were compared.
        FactPlace[] places = [.. measures.NewRuns.Select(run => new FactPlace(w.Bars(run.First, run.Last), run.Span, run.NoteIds))];
        return new MotifFact(
            "structure.new-material",
            FactLens.Structure,
            inferred ? FactCertainty.Inferred : FactCertainty.Detected,
            text,
            w.Say("analysis.structure.barsAreComparedByTheir", ("lineBasis", lineBasis)))
        {
            // The stream's line leaves the bars to the places ringed on the score; the others are the bars with notes, as the
            // count is (an empty bar is neither).
            Brief = repeated == 0
                ? null
                : w.Say("analysis.structure.barsRepeatEarlierOnesThe", ("repeated", repeated), ("newBarsCount", newBars.Count)),
            Places = places,
        };
    }

    /// <summary>"in bars 1–2, 5 and 9": runs of consecutive bars joined; "в тактах 1–2, 5 и 9".</summary>
    private static string InBarList(IReadOnlyList<int> bars, Words w) =>
        w.InBars(w.Joined([.. Words.Runs(bars).Select(run => Words.Range(run.First, run.Last))]), bars.Count == 1);
}