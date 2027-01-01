using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The rhythm facts as sentences (S1-A1), written from the measures of <c>MotifAnalyzer.Rhythm.cs</c>.
/// Nothing is measured here; the notes are read only to name the places a measure points at.
/// </summary>
internal static partial class MotifAnalyzer
{
    /// <summary>A list in a fact names at most this many places, then says how many more there are.</summary>
    internal const int MaxListed = 6;

    internal static string PerformanceBasis(Words w) => w.Say("analysis.rhythm.onsetsFallBetweenGridLines");

    internal static string SyncopationBasis(Words w) => w.Say("analysis.rhythm.anOnsetIsSyncopatedWhen");

    private static MotifFact DurationsFact(DurationMeasure measure, bool offGrid, Words w)
    {
        // Each length the text names is a place: the notes of that length.
        var parts = measure.Values.Select(value => value.Value.Counted(value.Notes.Length, w)).ToList();
        var places = measure.Values.Select(value => FactPlace.Of(value.Value.Notes(value.Notes.Length, w), value.Notes)).ToList();
        int other = measure.Other.Count;
        if (other > 0)
        {
            parts.Add(w.Say("analysis.rhythm.lengthsThatAreNoSingle", ("other", other)));
            places.Add(FactPlace.Of(w.Say("analysis.rhythm.noSingleNoteValue"), measure.Other));
        }

        string text = w.Say("analysis.rhythm.lengths", ("parts", string.Join(", ", parts)));
        MotifFact fact = offGrid
            ? new MotifFact("rhythm.durations", FactLens.Rhythm, FactCertainty.Uncertain, text, w.Say("analysis.rhythm.onsetsFallBetweenGridLinesAs"))
            : new MotifFact("rhythm.durations", FactLens.Rhythm, FactCertainty.Detected, text, w.Say("analysis.rhythm.readFromTheNotesLengths"));
        return fact with { Places = places };
    }

    private static MotifFact GridFact(GridMeasure measure, Note[] notes, Words w)
    {
        MetricPosition start = measure.Start;
        string startText = w.Say("analysis.rhythm.itStartsOnBeatOf", ("noBeatOffset", start.BeatOffset == 0), ("beat", start.Beat), ("bar", start.Bar));
        int onBeat = measure.OnBeat;
        string beats = w.Say("analysis.rhythm.ofOnsetsFallOnA", ("onBeat", onBeat), ("onsets", measure.Onsets));
        FactPlace startPlace = FactPlace.Of(w.Say("analysis.rhythm.start", ("place", Place(start, w))), notes.Where(note => note.Span.Onset == measure.First));

        int offGrid = measure.OffGrid;
        if (offGrid > 0)
        {
            return new MotifFact(
                "rhythm.grid",
                FactLens.Rhythm,
                FactCertainty.Uncertain,
                w.Say("analysis.rhythm.ofOnsetsFallBetweenThirty", ("offGrid", offGrid), ("onsets", measure.Onsets), ("beats", beats), ("startText", startText)),
                w.Say("analysis.rhythm.measuredFromTheBarLinesOffGrid"))
            {
                Places = [FactPlace.Of(w.Say("analysis.rhythm.betweenGridLines"), measure.OffGridNotes), startPlace],
            };
        }

        string grid = w.Say(s_grids[measure.Grid].Key, ("as", "grid"));
        if (measure.Triplets is { } triplets)
        {
            grid = w.Say("analysis.rhythm.grid", ("grid", grid), ("triplets", w.Say(s_grids[triplets].Key, ("as", "with"))));
        }

        return new MotifFact("rhythm.grid", FactLens.Rhythm, FactCertainty.Detected, w.Say("analysis.rhythm.onsetsFitWithBeats", ("grid", grid), ("beats", beats), ("startText", startText)), w.Say("analysis.rhythm.measuredFromTheBarLines"))
        {
            Places = [startPlace],
            Brief = w.Say("analysis.rhythm.onsetsFit", ("grid", grid)),
        };
    }

    private static MotifFact SilenceFact(SilenceMeasure measure, Words w)
    {
        IReadOnlyList<TickSpan> gaps = measure.Gaps;
        var places = gaps.Select(gap => new FactPlace(w.Say("analysis.rhythm.silence", ("lengthName", LengthName(gap.Duration, w))), gap, [])).ToList();
        string text = gaps.Count == 0
            ? w.Say("analysis.rhythm.noSilenceBetweenNotes")
            : w.Say("analysis.rhythm.silencesBetweenNotes", ("gapsCount", gaps.Count), ("gaps", string.Join(", ", gaps.Select(gap => LengthName(gap.Duration, w)))));
        if (measure.Opening is { } opening)
        {
            text += w.Say("analysis.rhythm.theSelectionOpensWithOf", ("lengthName", LengthName(opening.Duration, w)));
            places.Add(new FactPlace(w.Say("analysis.rhythm.openingSilence", ("lengthName", LengthName(opening.Duration, w))), opening, []));
        }

        return new MotifFact("rhythm.silences", FactLens.Rhythm, FactCertainty.Detected, $"{text}.", w.Say("analysis.rhythm.measuredWhereNoNoteOf"))
        {
            Places = places,
        };
    }

    /// <summary>"a quarter", or "a length that is no single note value"; "четверть".</summary>
    private static string LengthName(long ticks, Words w) => ValueOf(ticks) is { } value
        ? value.Length(w)
        : w.Say("analysis.rhythm.aLengthThatIsNo");

    private static MotifFact GroupingFact(GroupingMeasure measure, bool offGrid, Words w)
    {
        int[] counts = [.. measure.Beats.Select(beat => beat.Count)];
        string perBar = string.Join(" | ", measure.Beats
            .GroupBy(beat => beat.Bar)
            .Select(bar => string.Join(" ", bar.Select(beat => beat.Count))));

        string text = w.Say("analysis.rhythm.onsetsPerBeatBarBy", ("perBar", perBar));
        string brief = w.Say("analysis.rhythm.onsetsFromTo", ("least", counts.Min()), ("most", counts.Max()));
        if (measure.CommonBeats == counts.Length && counts.Length > 1)
        {
            brief = w.Say("analysis.rhythm.everyBeat", ("onsets", measure.Common));
            text += " " + brief;
        }
        else if (measure.CommonBeats * 2 > counts.Length)
        {
            brief = w.Say("analysis.rhythm.mostBeats", ("onsets", measure.Common), ("beats", measure.CommonBeats), ("of", counts.Length));
            text += " " + brief;
        }

        string basis = w.Say("analysis.rhythm.countedPerBeatOfThe");
        MotifFact fact = offGrid
            ? new MotifFact("rhythm.grouping", FactLens.Rhythm, FactCertainty.Uncertain, text, basis + PerformanceBasis(w))
            : new MotifFact("rhythm.grouping", FactLens.Rhythm, FactCertainty.Detected, text, basis);
        return counts.Length == 1 ? fact : fact with { Brief = brief };
    }

    private static MotifFact SyncopationFact(List<Syncopation> syncopations, bool offGrid, Words w)
    {
        List<FactPlace> found = SyncopationPlaces(syncopations, w);
        string text = found.Count == 0
            ? w.Say("analysis.rhythm.noSyncopationNoOnsetOff")
            : w.Say("analysis.rhythm.syncopationsListed", ("foundCount", found.Count), ("value", w.Listed([.. found.Select(place => place.Label)], MaxListed, "; ", "; ")));
        MotifFact fact = offGrid
            ? new MotifFact("rhythm.syncopation", FactLens.Rhythm, FactCertainty.Uncertain, text, SyncopationBasis(w) + PerformanceBasis(w))
            : new MotifFact("rhythm.syncopation", FactLens.Rhythm, FactCertainty.Detected, text, SyncopationBasis(w));
        return fact with
        {
            Places = found,
            Brief = found.Count == 0
                ? w.Say("analysis.rhythm.noSyncopation")
                : $"{Words.Capitalize(w.Say("analysis.rhythm.syncopations", ("foundCount", found.Count)))}.",
        };
    }

    /// <summary>Each syncopation as a place, named where it is, with the notes that sound past the beat or the bar line; shared with the syncopation share (S1-A5).</summary>
    internal static List<FactPlace> SyncopationPlaces(List<Syncopation> syncopations, Words w) =>
        [.. syncopations.Select(syncopation => FactPlace.Of(SyncopationLabel(syncopation, Place(syncopation.At, w), BarText.Spoken(w)), syncopation.Notes))];

    /// <summary>
    /// The syncopations of the chosen notes as places, for how a place's rhythm is made (<see cref="PlaceRhythm"/>): each
    /// named as a screen of version 2.0 writes it («после 2.1, до 2.2»), with the same in words for a screen reader.
    /// </summary>
    internal static List<(FactPlace Place, string Spoken)> SyncopationPlaces(Note[] chosen, MeterMap meter, Words w)
    {
        static string Label(Syncopation syncopation, BarText bars) => SyncopationLabel(syncopation, bars.At(syncopation.At), bars);
        BarText screen = BarText.OnScreen(w, meter);
        BarText spoken = BarText.Spoken(w);
        return [.. Syncopations(chosen, Hits(chosen.GroupBy(note => note.Span.Onset)), meter)
            .Select(syncopation => (FactPlace.Of(Label(syncopation, screen), syncopation.Notes), Label(syncopation, spoken)))];
    }

    /// <summary>
    /// Where the syncopation is (<paramref name="at"/>, as the text that shows it names a position) and what it is held
    /// over: "bar 2 after beat 1, held into beat 2", "bar 2 beat 3, held across the bar line"; on the screen "after 2.1, held into 2.2".
    /// </summary>
    private static string SyncopationLabel(Syncopation syncopation, string at, BarText bars)
    {
        MetricPosition from = syncopation.At;
        return from.BeatOffset == 0 || syncopation.AcrossBar
            ? bars.Words.Say("analysis.rhythm.heldAcrossTheBarLine", ("at", at))
            : bars.Words.Say("analysis.rhythm.heldInto", ("at", at), ("beat", bars.Beat(from.Bar, from.Beat + 1)));
    }

    private static MotifFact AccentFact(List<(Note Note, AccentKind Kind)> accented, int noteCount, MeterMap meter, MusicalKey key, Words w)
    {
        FactPlace[] places = [.. accented.Select(entry => FactPlace.Of(
            w.Say(
                "analysis.rhythm.atStrongAccent", ("midiNumber", key.Spell(entry.Note.Pitch.MidiNumber, w)), ("place", Place(meter.ToPosition(entry.Note.Span.Onset), w)),
                ("isStrongAccent", entry.Kind == AccentKind.StrongAccent)),
            [entry.Note]))];
        string? brief = accented.Count == 0
            ? null
            : w.Say("analysis.rhythm.accentsMarkedOnOfNotes", ("accentedCount", accented.Count), ("noteCount", noteCount));
        string text = brief is null
            ? w.Say("analysis.rhythm.noAccentsAreMarkedOn")
            : $"{brief}: " + w.Listed([.. places.Select(place => place.Label)], MaxListed, "; ", "; ") + ".";
        return new MotifFact("rhythm.accents", FactLens.Rhythm, FactCertainty.Detected, text, w.Say("analysis.rhythm.readFromTheAccentMarks"))
        {
            Places = places,
            Brief = brief is null ? null : $"{brief}.",
        };
    }

    private static MotifFact PatternFact(PatternMeasure measure, Note[] notes, MeterMap meter, bool offGrid, Words w)
    {
        var sentences = new List<string>();
        var places = new List<FactPlace>();
        string[] barGroups = [.. measure.RepeatedBars.Select(group => w.Joined([.. group.Select(bar => bar.ToString(CultureInfo.InvariantCulture))]))];
        if (barGroups.Length > 0)
        {
            string others = string.Concat(barGroups.Skip(1).Select(group => w.Say("analysis.rhythm.soDoBars", ("group", group))));
            sentences.Add(w.Say("analysis.rhythm.barsHaveTheSameRhythm", ("first", barGroups[0]), ("others", others)));

            // Each bar of a group is a place, the bar with the notes that start in it.
            places.AddRange(measure.RepeatedBars.SelectMany(group => group.Select(bar => SlotPlace(w.Say("analysis.rhythm.bar", ("bar", bar)), meter.GetBar(bar).Span, notes))));
        }

        if (measure.Figure is { } figure)
        {
            string name = FigureName(figure, w);
            int count = measure.FigureBeats.Count;
            sentences.Add(w.Say("analysis.rhythm.theFigureFillsBeats", ("name", name), ("count", count)));

            // Each beat the figure fills is a place, the beat with the notes that start in it.
            places.AddRange(measure.FigureBeats.Select(beat => SlotPlace($"{name}, {Place(meter.ToPosition(beat.Start), w)}", TickSpan.FromBounds(beat.Start, beat.End), notes)));
        }

        string text = sentences.Count == 0
            ? w.Say("analysis.rhythm.noBarRhythmOrBeat")
            : string.Join(" ", sentences);
        string basis = w.Say("analysis.rhythm.barsAreComparedByWhere");
        MotifFact fact = offGrid
            ? new MotifFact("rhythm.patterns", FactLens.Rhythm, FactCertainty.Uncertain, text, basis + PerformanceBasis(w))
            : new MotifFact("rhythm.patterns", FactLens.Rhythm, FactCertainty.Detected, text, basis);
        return fact with { Places = places, Brief = sentences.Count > 1 ? sentences[0] : null };
    }

    /// <summary>A beat figure by its note values: "eighth–eighth", "sixteenth rest–sixteenth–eighth"; «пауза шестнадцатая–восьмая».</summary>
    private static string FigureName(BeatFigure figure, Words w)
    {
        var parts = new List<string>();
        if (figure.Rest != 0)
        {
            parts.Add(w.Say("analysis.rhythm.rest", ("valueName", ValueName(figure.Rest, w))));
        }

        parts.AddRange(figure.Lengths.Select(length => ValueName(length, w)));
        return string.Join("–", parts);
    }

    /// <summary>A bar or a beat as a place: its own span, with the notes that start in it.</summary>
    internal static FactPlace SlotPlace(string label, TickSpan slot, Note[] notes) =>
        new(label, slot, [.. notes.Where(note => slot.Contains(note.Span.Onset)).Select(note => note.Id)]);

    /// <summary>"sixteenth", or "odd length" for a length that is no single note value; "шестнадцатая".</summary>
    internal static string ValueName(long ticks, Words w) => ValueOf(ticks)?.Name(w) ?? w.Say("analysis.rhythm.oddLength");
}