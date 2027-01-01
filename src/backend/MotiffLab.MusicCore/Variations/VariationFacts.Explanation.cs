using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Variations;

/// <summary>
/// The explanation's sentences (S1-E4): what the diff changed, the copies of a sequence, what stayed
/// as it was, and the lengths they name, written from <see cref="DiffMeasures"/>, <see cref="CopyMove"/> and the Keep
/// checks. No notes are compared here; that is <c>VariationFacts.cs</c>.
/// </summary>
internal static partial class VariationFacts
{
    /// <summary>
    /// "Unchanged: pitches, pitch order and register.", naming every property the diff shows the step
    /// left as it was; the bass is named only when the source has one apart from its melody, and a
    /// melody kept only by its pitch classes (footnote 3) is named as such.
    /// </summary>
    private static string Unchanged(IReadOnlyList<KeepCheck> properties, MotifTexture before, bool sameMelody, Words w)
    {
        string[] names = [.. properties
            .Where(check => check.Status == KeepStatus.Kept && (check.Property != KeepProperty.Bass || !before.IsSingleLine))
            .Select(check => check.Property switch
            {
                KeepProperty.Pitches => w.Say("variations.variationExplanation.pitches"),
                KeepProperty.PitchOrder => w.Say("variations.variationExplanation.pitchOrder"),
                KeepProperty.Contour => w.Say("variations.variationExplanation.contour"),
                KeepProperty.Intervals => w.Say("variations.variationExplanation.intervals"),
                KeepProperty.Rhythm => w.Say("variations.variationExplanation.rhythm"),
                KeepProperty.Melody => sameMelody ? w.Say("variations.variationExplanation.melodyPitches") : w.Say("variations.variationExplanation.melodyPitchClasses"),
                KeepProperty.Bass => w.Say("variations.variationExplanation.bassPitches"),
                KeepProperty.Harmony => w.Say("variations.variationExplanation.harmony"),
                KeepProperty.Register => w.Say("variations.variationExplanation.register"),
                _ => check.Property.ToString().ToLowerInvariant(),
            })];
        return names.Length == 0 ? "" : w.Say("variations.variationExplanation.unchanged", ("names", w.Joined(names)));
    }

    /// <summary>"3 quarter notes", "1 eighth", "5 sixteenths", or ticks when the length is finer than that.</summary>
    public static string Length(long ticks) => Length(ticks, Words.English);

    /// <summary>
    /// The length in a language: "1 eighth"; "1 восьмая", or after a preposition that takes the
    /// accusative ("на 1 восьмую позже") when <paramref name="accusative"/> is set.
    /// </summary>
    public static string Length(long ticks, Words words, bool accusative = false)
    {
        (long unit, string key) = ticks switch
        {
            _ when ticks % CanonicalTime.TicksPerQuarter == 0 => (CanonicalTime.TicksPerQuarter, "variations.length.quarter"),
            _ when ticks % (CanonicalTime.TicksPerQuarter / 2) == 0 => (CanonicalTime.TicksPerQuarter / 2, "variations.length.eighth"),
            _ when ticks % (CanonicalTime.TicksPerQuarter / 4) == 0 => (CanonicalTime.TicksPerQuarter / 4, "variations.length.sixteenth"),
            _ when ticks % (CanonicalTime.TicksPerQuarter / 8) == 0 => (CanonicalTime.TicksPerQuarter / 8, "variations.length.thirtySecond"),
            _ => (1L, "variations.length.tick"),
        };
        return words.Say(key, ("count", (int)(ticks / unit)), ("as", accusative ? "accusative" : "name"));
    }

    private static string Explain(DiffMeasures m, CopyMove? sequence, Words w)
    {
        if (m.Changed == 0 && m.Added == 0 && m.Removed == 0)
        {
            return w.Say("variations.variationExplanation.theSelectionHasNoNotes");
        }

        var sentences = new List<string>();
        if (m.Added > 0)
        {
            sentences.Add(w.Say("variations.variationExplanation.notesAreAdded", ("added", m.Added)));
        }

        if (sequence is { } copies)
        {
            sentences.Add(SequenceText(copies, w));
        }

        if (m.Removed > 0)
        {
            sentences.Add(w.Say("variations.variationExplanation.notesAreRemoved", ("removed", m.Removed)));
        }

        if (m.Changed > 0)
        {
            sentences.AddRange(KeptNotes(m, w));
        }

        return string.Join(" ", sentences);
    }

    /// <summary>What happened to the notes kept by id: their pitches, the melody's intervals, lengths, velocities, onsets and the motif's extent.</summary>
    private static IEnumerable<string> KeptNotes(DiffMeasures m, Words w)
    {
        int count = m.Changed;
        int pitchChanges = m.PitchChanges;
        yield return pitchChanges == 0
            ? w.Say("variations.variationExplanation.thePitchSequenceIsUnchanged")
            : w.Say("variations.variationExplanation.ofNotesChangePitch", ("pitchChanges", pitchChanges), ("count", count), ("notesOf", NotesOf(count, w)));
        if (pitchChanges > 0 && m.MelodySteps is { } melody)
        {
            yield return w.Say("variations.variationExplanation.theMelodysIntervalsInSemitones", ("signed", Signed(melody.From)), ("signed2", Signed(melody.To)));
        }

        yield return Lengths(m, w);
        int louder = m.Louder;
        int softer = m.Softer;
        if (louder + softer > 0)
        {
            yield return w.Say(
                "variations.variationExplanation.ofNotesChangeVelocityLouder", ("louder", louder + softer), ("count", count), ("louder2", louder), ("softer", softer),
                ("notesOf", NotesOf(count, w)));
        }

        yield return Onsets(m, w);
        long lengthBefore = m.ExtentBefore;
        long lengthAfter = m.ExtentAfter;
        if (lengthBefore != lengthAfter)
        {
            yield return w.Say("variations.variationExplanation.fromItsFirstOnsetTo", ("length", Length(lengthAfter, w, accusative: true)), ("length2", Length(lengthBefore, w)));
        }
    }

    private static string Lengths(DiffMeasures m, Words w)
    {
        int count = m.Changed;
        int lengthChanges = m.LengthChanges;
        return m.Doubled ? w.Say("variations.every.twiceAsLong", ("count", count))
            : m.Halved ? w.Say("variations.every.halfAsLong", ("count", count))
            : lengthChanges == 0 ? w.Say("variations.variationExplanation.everyNoteKeepsItsLength")
            : w.Say("variations.variationExplanation.ofNotesChangeLength", ("lengthChanges", lengthChanges), ("count", count), ("notesOf", NotesOf(count, w)));
    }

    private static string Onsets(DiffMeasures m, Words w)
    {
        int count = m.Changed;
        int moved = m.Moved;
        if (moved == 0)
        {
            return w.Say("variations.variationExplanation.everyNoteStartsWhereIt");
        }

        if (m.Shift is { } shift)
        {
            return w.Say("variations.every.starts", ("count", count), ("length", Length(Math.Abs(shift), w, accusative: true)), ("later", shift > 0));
        }

        return m.GapsDouble ? w.Say("variations.onsets.gapsDouble", ("moved", moved), ("count", count))
            : m.GapsHalve ? w.Say("variations.onsets.gapsHalve", ("moved", moved), ("count", count))
            : w.Say("variations.variationExplanation.ofNotesStartAtA", ("moved", moved), ("count", count), ("notesOf", NotesOf(count, w)));
    }

    /// <summary>
    /// "The motif repeats 2 times, each copy a 2nd higher in the key's scale than the one before, keeping its rhythm."
    /// </summary>
    private static string SequenceText(CopyMove move, Words w)
    {
        int distance = Math.Abs(move.Distance);
        bool up = move.Distance > 0;
        return move.InScale ? w.Say("variations.sequence.byScale", ("repeats", move.Repeats), ("steps", distance), ("number", distance + 1), ("up", up))
            : distance == 0 ? w.Say("variations.sequence.samePitch", ("repeats", move.Repeats))
            : w.Say("variations.sequence.byInterval", ("repeats", move.Repeats), ("interval", w.IntervalBy(distance)), ("up", up));
    }

    private static string Signed(int[] steps) => string.Join(" ", steps.Select(static step => step switch
    {
        > 0 => $"+{step}",
        < 0 => $"−{-step}",
        _ => "0",
    }));

    /// <summary>"из 5 нот", "из 1 ноты".</summary>
    private static string NotesOf(int count, Words w) => w.Say("variations.variationExplanation.ofNotes", ("count", count));
}