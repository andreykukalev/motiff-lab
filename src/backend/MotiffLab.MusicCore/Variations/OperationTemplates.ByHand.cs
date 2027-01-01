using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Variations;

internal static partial class OperationTemplates
{
    /// <summary>
    /// "By hand, E at beat 2 of bar 1 is removed.", "By hand, F is added at beat 3 of bar 1, lasting
    /// 1 eighth.", or "By hand, E at beat 2 of bar 1 changes: pitch to F, velocity from 80 to 90.",
    /// when exactly one note was removed, added or changed.
    /// </summary>
    private static string? Edited(IReadOnlyList<NoteChange> changes, MotifTexture before, MotifTexture after, MeterMap meter, Words w)
    {
        Note[] removed = Added(after, before);
        Note[] added = Added(before, after);
        NoteChange[] changed = [.. changes.Where(static change => NoteValues.Of(change.Before) != NoteValues.Of(change.After))];
        return (removed.Length, added.Length, changed.Length) switch
        {
            (1, 0, 0) => w.Say("variations.byHand.byHandAtIsRemoved", ("pitch", w.Name(removed[0].Pitch)), ("place", Place(removed[0].Span.Onset, meter, w))),
            (0, 1, 0) => w.Say(
                "variations.byHand.byHandIsAddedAt", ("pitch", w.Name(added[0].Pitch)), ("place", Place(added[0].Span.Onset, meter, w)),
                ("length", VariationFacts.Length(added[0].Span.Duration, w))),
            (0, 0, 1) => w.Say(
                "variations.byHand.byHandAtChanges", ("pitch", w.Name(changed[0].Before.Pitch)), ("place", Place(changed[0].Before.Span.Onset, meter, w)),
                ("edits", string.Join(", ", Edits(changed[0], meter, w)))),
            _ => null,
        };
    }

    private static IEnumerable<string> Edits(NoteChange change, MeterMap meter, Words w)
    {
        if (change.PitchChanged)
        {
            yield return w.Say("variations.byHand.pitchTo", ("pitch", w.Name(change.After.Pitch)));
        }

        if (change.OnsetChanged)
        {
            yield return w.Say("variations.byHand.startTo", ("place", Place(change.After.Span.Onset, meter, w)));
        }

        if (change.DurationChanged)
        {
            yield return w.Say(
                "variations.byHand.lengthFromTo", ("length", VariationFacts.Length(change.Before.Span.Duration, w)),
                ("length2", VariationFacts.Length(change.After.Span.Duration, w)));
        }

        if (change.Before.Velocity != change.After.Velocity)
        {
            yield return w.Say("variations.byHand.velocityFromTo", ("velocity", change.Before.Velocity), ("velocity2", change.After.Velocity));
        }
    }
}