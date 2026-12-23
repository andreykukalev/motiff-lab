using System.Globalization;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// Two copies' <see cref="OwnReading"/>s merged against the one both last agreed on (0026 S4, S5; decision record 0046),
/// a chord and a section by its place, a key by where it starts: what one side set, changed or took away comes in. What
/// both said of one place differently, and a chord or a section of the other copy that would lie over one of
/// <c>mine</c>, stays mine and is recorded, so the other copy is kept beside and nothing the musician set is lost
/// silently. Pure.
/// </summary>
internal static class OwnReadingMerge
{
    /// <summary>The reading of <paramref name="mine"/> (the copy that won) with what <paramref name="theirs"/> brings; <paramref name="before"/> null is a union.</summary>
    public static OwnReading Merged(OwnReading mine, OwnReading theirs, OwnReading? before, List<MergeConflict> conflicts)
    {
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        ArgumentNullException.ThrowIfNull(conflicts);
        OwnReading was = before ?? OwnReading.None;
        return OwnReading.Of(
            Places(mine.Chords, theirs.Chords, was.Chords, static (one, other) => one.Says(other), MergeRules.OwnChordsPath, conflicts),
            Entities(mine.Keys, theirs.Keys, was.Keys, static key => Id(key.From), static (one, other) => one == other, MergeRules.OwnKeysPath, conflicts),
            Places(mine.Sections, theirs.Sections, was.Sections, static (one, other) => one == other, MergeRules.OwnSectionsPath, conflicts)) with
        {
            // What waits with other Notes is as it was set there, so it only comes or goes.
            Waiting = ThreeWay.Merged(ByItself(mine), ByItself(theirs), ByItself(was), static (one, _, _) => one),
        };
    }

    /// <summary>
    /// The three copies with the musician's own reading placed in the working notes of <paramref name="kept"/>, the copy that
    /// won with the Notes merged, when their own are others: it is found there by its bars or waits (<see cref="FollowedWork"/>), and never
    /// lies over music it was not said of. What waits with Notes the merge has not goes with them; what the other copy set
    /// there since the base is recorded, so that copy is kept beside.
    /// </summary>
    public static (Project Mine, Project Theirs, Project? Base) OnNotesOf(Project kept, Project mine, Project theirs, Project? @base, List<MergeConflict> conflicts)
    {
        ArgumentNullException.ThrowIfNull(kept);
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        ArgumentNullException.ThrowIfNull(conflicts);
        HashSet<string> known = [kept.NotesId, .. kept.Sources.Notes.Select(static notes => notes.Id), .. Project.UnknownIds(kept.Unknown, "notes")];
        OwnReading Placed(Project copy) => copy.NotesId == kept.NotesId || copy.OwnReading.IsEmpty ? copy.OwnReading
            : FollowedWork.Of(copy, kept with { OwnReading = copy.OwnReading })?.Project.OwnReading ?? copy.OwnReading;
        bool Gone(string notes) => !known.Contains(notes);
        OwnReading placed = Placed(theirs), was = @base is null ? OwnReading.None : Placed(@base);
        if (placed.Waiting.Any(word => Gone(word.Home!.Notes) && !was.Waiting.Contains(word)))
        {
            conflicts.Add(new MergeConflict(MergeRules.OwnWaitingPath, null));
        }

        return (mine with { OwnReading = mine.OwnReading.WithoutNotes(Gone) }, theirs with { OwnReading = placed.WithoutNotes(Gone) }, @base is null ? null : @base with { OwnReading = was.WithoutNotes(Gone) });
    }

    private static Dictionary<IOwnWord, IOwnWord> ByItself(OwnReading own) => own.Waiting.Distinct().ToDictionary(static each => each);

    /// <summary>The places merged by their spans, but those of the other copy that would lie over one of mine.</summary>
    private static List<T> Places<T>(IReadOnlyList<T> mine, IReadOnlyList<T> theirs, IReadOnlyList<T> was, Func<T, T, bool> same, string path, List<MergeConflict> conflicts)
        where T : class, IOwnPlace<T>
    {
        List<T> merged = Entities(mine, theirs, was, static place => Id(place.Span), same, path, conflicts);
        HashSet<TickSpan> ours = [.. mine.Select(static place => place.Span)];
        T[] held = [.. merged.Where(place => ours.Contains(place.Span))];
        foreach (T place in merged.Where(place => !ours.Contains(place.Span) && held.Any(other => other.Span.Overlaps(place.Span))).ToList())
        {
            merged.Remove(place);
            conflicts.Add(new MergeConflict(path, Id(place.Span)));
        }

        return merged;
    }

    /// <summary>The entities merged three-way by <paramref name="id"/>; one both changed, and not to the same (<paramref name="same"/>), stays mine and is recorded.</summary>
    private static List<T> Entities<T>(IReadOnlyList<T> mine, IReadOnlyList<T> theirs, IReadOnlyList<T> was, Func<T, string> id, Func<T, T, bool> same, string path, List<MergeConflict> conflicts)
        where T : class
    {
        T Both(T one, T other, T? old)
        {
            if (same(one, other) || other.Equals(old))
            {
                return one;
            }

            if (one.Equals(old))
            {
                return other;
            }

            conflicts.Add(new MergeConflict(path, id(one)));
            return one;
        }

        return ThreeWay.Merged(mine.ToDictionary(id), theirs.ToDictionary(id), was.ToDictionary(id), Both);
    }

    /// <summary>An entity's key as <see cref="MergeRules.Keyed"/> reads it from the file.</summary>
    private static string Id(TickSpan span) => string.Create(CultureInfo.InvariantCulture, $"{span.Onset.Value}|{span.Duration}");

    private static string Id(Tick from) => from.Value.ToString(CultureInfo.InvariantCulture);
}