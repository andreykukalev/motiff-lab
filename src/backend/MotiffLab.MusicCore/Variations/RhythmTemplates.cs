using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Variations.OperationTemplates;

namespace MotiffLab.MusicCore.Variations;

/// <summary>The opening sentences of the steps that change rhythm, articulation, density and accents (<see cref="OperationTemplates"/>).</summary>
internal static class RhythmTemplates
{
    /// <summary>
    /// "3 notes that started on a beat now start 1 eighth ahead of it: beats 2, 3 and 4 of bar 1.",
    /// when every note that moved started on a beat and now starts half that beat earlier.
    /// </summary>
    internal static string? Anticipated(IReadOnlyList<NoteChange> changes, MeterMap meter, Words w)
    {
        NoteChange[] moved = [.. changes.Where(static change => change.OnsetChanged)];
        if (moved.Length == 0 || !moved.All(change => AheadOfBeat(change, meter)))
        {
            return null;
        }

        long[] early = [.. moved.Select(static change => change.Before.Span.Onset.Value - change.After.Span.Onset.Value).Distinct()];
        string beats = Beats(moved.Select(static change => change.Before.Span.Onset), meter, w);
        string earlier = early.Length == 1
            ? w.Say("variations.rhythm.earlierBy", ("length", VariationFacts.Length(early[0], w, accusative: true)))
            : w.Say("variations.rhythm.earlierByHalfABeat");
        return w.Say("variations.rhythm.anticipated", ("notes", moved.Length), ("earlier", earlier), ("beats", beats));
    }

    private static bool AheadOfBeat(NoteChange change, MeterMap meter)
    {
        Tick onset = change.Before.Span.Onset;
        long beat = meter.SignatureAt(onset).BeatTicks;
        return meter.ToPosition(onset).BeatOffset == 0 && beat % 2 == 0 && change.After.Span.Onset.Value == onset.Value - (beat / 2);
    }

    /// <summary>
    /// "2 pairs of equal notes become long–short, 3 sixteenths then 1 sixteenth, starting on beats 1
    /// and 3 of bar 1.", when every note that changed is in a pair a length apart: the first now
    /// sounds half that length longer, and the second starts half that length later.
    /// </summary>
    internal static string? Dotted(IReadOnlyList<NoteChange> changes, MeterMap meter, Words w)
    {
        NoteChange[] changed = [.. changes.Where(static change => change.OnsetChanged || change.DurationChanged)];
        NoteChange[] firsts = [.. changed.Where(static change => !change.OnsetChanged && change.After.Span.Duration > change.Before.Span.Duration)];
        NoteChange[] seconds = [.. changed.Where(static change => change.After.Span.Onset > change.Before.Span.Onset && change.After.Span.Duration <= change.Before.Span.Duration)];
        if (firsts.Length == 0 || firsts.Length + seconds.Length != changed.Length)
        {
            return null;
        }

        static long Grown(NoteChange first) => first.After.Span.Duration - first.Before.Span.Duration;
        static long Shift(NoteChange second) => second.After.Span.Onset.Value - second.Before.Span.Onset.Value;
        bool paired = firsts.All(first => seconds.Any(second => Shift(second) == Grown(first) && second.Before.Span.Onset.Value == first.Before.Span.Onset.Value + (2 * Grown(first))))
            && seconds.All(second => firsts.Any(first => Grown(first) == Shift(second) && first.Before.Span.Onset.Value == second.Before.Span.Onset.Value - (2 * Shift(second))));
        if (!paired)
        {
            return null;
        }

        Tick[] starts = [.. firsts.Select(static change => change.Before.Span.Onset).Distinct().Order()];
        long[] lengths = [.. firsts.Select(static change => 2 * Grown(change)).Distinct()];
        string shape = lengths.Length == 1
            ? w.Say("variations.rhythm.then", ("length", VariationFacts.Length(lengths[0] * 3 / 2, w)), ("length2", VariationFacts.Length(lengths[0] / 2, w)))
            : w.Say("variations.rhythm.theFirstOfEachPair");
        return w.Say("variations.rhythm.dotted", ("pairs", starts.Length), ("shape", shape), ("starts", Beats(starts, meter, w)));
    }

    /// <summary>
    /// "Only note lengths change: 9 notes sound shorter.", or "… 4 notes sound longer.", when every
    /// note that changed kept its pitch and onset and all of them changed length the same way.
    /// </summary>
    internal static string? Articulated(IReadOnlyList<NoteChange> changes, Words w)
    {
        NoteChange[] changed = [.. changes.Where(static change => change.DurationChanged)];
        if (changed.Length == 0 || changes.Any(static change => change.PitchChanged || change.OnsetChanged))
        {
            return null;
        }

        bool shorter = changed.All(static change => change.After.Span.Duration < change.Before.Span.Duration);
        bool longer = changed.All(static change => change.After.Span.Duration > change.Before.Span.Duration);
        if (!shorter && !longer)
        {
            return null;
        }

        return w.Say("variations.rhythm.articulated", ("notes", changed.Length), ("shorter", shorter));
    }

    /// <summary>
    /// V7: "3 notes are split into repeated notes at their pitches: 7 notes now sound where 3 did.", "4 repeated notes
    /// are merged into 2 longer notes at the same pitches.", "5 notes now end 1 eighth before the next note, leaving a
    /// rest; every note starts where it did.", or "3 notes are now held to the next note, so the rests between them
    /// go; every note starts where it did.", when the diff has that shape and no pitch or onset changed.
    /// </summary>
    internal static string? Densified(IReadOnlyList<NoteChange> changes, MotifTexture before, MotifTexture after, Words w)
    {
        if (changes.Any(static change => change.PitchChanged || change.OnsetChanged))
        {
            return null;
        }

        Note[] added = Added(before, after);
        Note[] removed = Added(after, before);
        NoteChange[] shorter = [.. changes.Where(static change => change.After.Span.Duration < change.Before.Span.Duration)];
        NoteChange[] longer = [.. changes.Where(static change => change.After.Span.Duration > change.Before.Span.Duration)];
        return added.Length > 0 || removed.Length > 0
            ? Split(added, removed, shorter, longer, w) ?? Merged(added, removed, shorter, longer, w)
            : Shortened(shorter, longer, after, w) ?? Held(shorter, longer, after, w);
    }

    /// <summary>V7, notes split into repeats: every note added is a repeat inside a shortened note at its pitch.</summary>
    private static string? Split(Note[] added, Note[] removed, NoteChange[] shorter, NoteChange[] longer, Words w)
    {
        if (added.Length == 0 || removed.Length > 0 || longer.Length > 0 || shorter.Length == 0
            || !added.All(note => shorter.Any(change => change.Before.Pitch == note.Pitch && change.Before.Span.Contains(note.Span.Onset))))
        {
            return null;
        }

        int total = shorter.Length + added.Length;
        return w.Say(
            "variations.rhythm.notesAreSplitIntoRepeated", ("shorterCount", shorter.Length), ("total", total), ("notesIn", NotesIn(shorter.Length, w)),
            ("notesIn2", NotesIn(total, w)));
    }

    /// <summary>V7, repeats merged: every note removed is a repeat inside a lengthened note at its pitch.</summary>
    private static string? Merged(Note[] added, Note[] removed, NoteChange[] shorter, NoteChange[] longer, Words w)
    {
        if (removed.Length == 0 || added.Length > 0 || shorter.Length > 0 || longer.Length == 0
            || !removed.All(note => longer.Any(change => change.After.Pitch == note.Pitch && change.After.Span.Contains(note.Span.Onset))))
        {
            return null;
        }

        int total = removed.Length + longer.Length;
        return w.Say("variations.rhythm.repeatedNotesAreMergedInto", ("total", total), ("longerCount", longer.Length), ("notesIn", NotesIn(total, w)));
    }

    /// <summary>V7, more air: only shortened notes, each now ending before the next melody note.</summary>
    private static string? Shortened(NoteChange[] shorter, NoteChange[] longer, MotifTexture after, Words w)
    {
        if (shorter.Length == 0 || longer.Length > 0)
        {
            return null;
        }

        long?[] gaps = [.. shorter.Select(change => Gap(change, after))];
        if (gaps.Any(static gap => gap is not > 0))
        {
            return null;
        }

        string rest = gaps.Distinct().Count() == 1
            ? w.Say(
                "variations.rhythm.beforeTheNextNoteLeaving", ("length", VariationFacts.Length(gaps[0]!.Value, w)),
                ("length2", VariationFacts.Length(gaps[0]!.Value, w, accusative: true)))
            : w.Say("variations.rhythm.beforeTheNextNoteLeavingA");
        return w.Say("variations.rhythm.notesNowEndEveryNote", ("shorterCount", shorter.Length), ("rest", rest), ("notesIn", NotesIn(shorter.Length, w)));
    }

    /// <summary>V7, rests filled: only lengthened notes, each now held to the next melody note.</summary>
    private static string? Held(NoteChange[] shorter, NoteChange[] longer, MotifTexture after, Words w)
    {
        if (longer.Length == 0 || shorter.Length > 0 || !longer.All(change => Gap(change, after) == 0))
        {
            return null;
        }

        return w.Say("variations.rhythm.notesAreNowHeldTo", ("longerCount", longer.Length), ("notesIn", NotesIn(longer.Length, w)));
    }

    /// <summary>How long after a changed note's end the next melody note starts; null when no melody note starts after it.</summary>
    private static long? Gap(NoteChange change, MotifTexture after) =>
        after.Melody.Where(note => note.Span.Onset > change.After.Span.Onset).Select(note => (long?)(note.Span.Onset.Value - change.After.Span.End.Value)).FirstOrDefault();

    /// <summary>
    /// V8: "The accents move: 4 notes now play louder, at velocity 100, and 12 softer, at velocity 70; every pitch,
    /// onset and length is unchanged.", when only velocities changed.
    /// </summary>
    internal static string? Accented(IReadOnlyList<NoteChange> changes, Words w)
    {
        NoteChange[] changed = [.. changes.Where(static change => change.Before.Velocity != change.After.Velocity)];
        if (changed.Length == 0 || changes.Any(static change => change.PitchChanged || change.OnsetChanged || change.DurationChanged))
        {
            return null;
        }

        NoteChange[] louder = [.. changed.Where(static change => change.After.Velocity > change.Before.Velocity)];
        NoteChange[] softer = [.. changed.Where(static change => change.After.Velocity < change.Before.Velocity)];
        string At(NoteChange[] group) => group.Select(static change => change.After.Velocity).Distinct().Count() == 1
            ? w.Say("variations.rhythm.atVelocity", ("velocity", group[0].After.Velocity))
            : string.Empty;
        string[] parts =
        [
            .. louder.Length == 0 ? [] : new[] { w.Say("variations.rhythm.louder", ("notes", louder.Length), ("at", At(louder))) },
            .. softer.Length == 0 ? [] : new[] { w.Say("variations.rhythm.softer", ("notes", softer.Length), ("at", At(softer))) },
        ];
        return w.Say("variations.rhythm.accented", ("both", parts.Length == 2), ("first", parts[0]), ("second", parts[^1]));
    }
}