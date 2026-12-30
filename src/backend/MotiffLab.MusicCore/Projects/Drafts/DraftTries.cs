using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A row of a place under the written one: a try, or music an older draft holds there.</summary>
/// <param name="Id">Its variant's id, or <see cref="TryRecipe.Result"/>.</param>
/// <param name="Variant">Null for the result of the steps of an older draft's journal, worked out and not kept.</param>
/// <param name="Recipe">How the try was made; null for what is not a try, whose change makes one from it, and for a try of a later build, only heard here.</param>
internal sealed record TryRow(string Id, DraftVariant? Variant, SourceMusic Music, TryRecipe? Recipe);

/// <summary>
/// The tries of a draft's place (brief 4.10.6): what is written is the place's base, never changed, and each try is another
/// of its variants, made by music-core from a row and the musician's changes (<see cref="TryRecipe"/>). A draft of an older
/// build opens as it is: its other variants and what its journal's steps made are rows too, and changing one makes a try
/// from it. Pure: every change gives a new draft.
/// </summary>
internal static class DraftTries
{
    /// <summary>
    /// The rows under the written one, in the order they were put in, the result of an older draft's steps first. A place
    /// with nothing but what is written has one: «Проба 1», still as written, which comes into the file with its first change.
    /// </summary>
    public static IReadOnlyList<TryRow> Rows(Draft draft, DraftPlace place)
    {
        ArgumentNullException.ThrowIfNull(draft);
        ArgumentNullException.ThrowIfNull(place);
        List<TryRow> rows = [.. place.Variants.Where(variant => variant.Id != place.Base).Select(static variant => new TryRow(variant.Id, variant, variant.Music, TryRecipe.Of(variant)))];
        if (draft.StepsOf(place.Id).Count > 0 && draft.ResultOf(place.Id).Music is { Notes.Count: > 0 } result && !Same(result, place.BaseVariant.Music))
        {
            rows.Insert(0, new TryRow(TryRecipe.Result, null, result, null));
        }

        return rows.Count > 0 ? rows : [new TryRow(place.Base, place.BaseVariant, place.BaseVariant.Music, new TryRecipe(place.Base))];
    }

    /// <summary>
    /// The row <paramref name="row"/> of the place changed by <paramref name="change"/>: a try in its place, another row as a
    /// new try from it, at the end. Answers the draft and the try's id.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    /// <exception cref="InvalidOperationException">A change the notes cannot take, or a try of a later build, its message the musician's.</exception>
    public static (Draft Draft, string Try) Changed(Draft draft, string placeId, string row, Func<TryRecipe, TryRecipe> change, DateTimeOffset at, IdSource ids, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant? variant = row == place.Base ? null : place.Find(row);
        if (variant is null || !TryRecipe.IsTry(variant))
        {
            return Put(draft, place, change(new TryRecipe(RowOf(draft, place, row))), at, ids, words);
        }

        TryRecipe was = TryRecipe.Of(variant) ?? throw Later(words);
        TryRecipe now = change(was);
        if (now == was)
        {
            return (draft, variant.Id);
        }

        DraftVariant made = Made(draft, place, now, variant.Id, variant.AddedAt, words);
        return (draft.WithPlace(place.With([.. place.Variants.Select(each => each.Id == variant.Id ? made : each)], place.Base), draft.Steps), variant.Id);
    }

    /// <summary>
    /// «Новая проба»: a copy of the row <paramref name="row"/> with <paramref name="change"/>, at the end: a try's with its
    /// changes and without its name, what is written as it is. The first copy in a place that has only what is written
    /// brings in the «Проба 1» already seen there too.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    /// <exception cref="InvalidOperationException">As <see cref="Changed"/>.</exception>
    public static (Draft Draft, string Try) Copied(Draft draft, string placeId, string row, Func<TryRecipe, TryRecipe> change, DateTimeOffset at, IdSource ids, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        TryRecipe recipe = place.Find(row) is { } variant && TryRecipe.IsTry(variant)
            ? (TryRecipe.Of(variant) ?? throw Later(words)) with { Name = null }
            : new TryRecipe(RowOf(draft, place, row));
        if (Rows(draft, place) is [var only] && only.Id == place.Base)
        {
            draft = Put(draft, place, only.Recipe!, at, ids, words).Draft;
            place = PlaceOf(draft, placeId);
        }

        return Put(draft, place, change(recipe), at, ids, words);
    }

    /// <summary>
    /// The place without the row <paramref name="row"/>. A try goes: no other needs it, as a copy of a try starts from the row
    /// the try started from. Any other row may be what a try starts from, and an older draft's copy is found nowhere else, so
    /// it goes to the draft's shelf (<see cref="Draft.Placed"/>).
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or variant in it.</exception>
    /// <exception cref="ArgumentException">What is written, which stays.</exception>
    public static Draft Without(Draft draft, string placeId, string row)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant variant = place.Find(row) ?? throw new KeyNotFoundException($"The place {placeId} has no variant {row}.");
        return row != place.Base && TryRecipe.IsTry(variant)
            ? draft.WithPlace(place.With([.. place.Variants.Where(each => each.Id != row)], place.Base), [.. draft.Steps.Except(draft.StepsNaming(row))])
            : draft.Placed(row, DraftDrop.Shelf, null);
    }

    /// <summary>
    /// The draft with the tries of the place made again over its base cut again (<see cref="PlaceLength.Resized"/>), so they
    /// keep standing bar under bar with it; one whose change the new notes cannot take keeps the music it had.
    /// </summary>
    public static Draft Rebuilt(Draft draft, string placeId)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant Again(DraftVariant variant)
        {
            if (variant.Id == place.Base || TryRecipe.Of(variant) is not { } recipe || (recipe.From != place.Base && recipe.From != TryRecipe.Result))
            {
                return variant;
            }

            try
            {
                return Made(draft, place, recipe, variant.Id, variant.AddedAt, Words.English);
            }
            catch (InvalidOperationException)
            {
                return variant;
            }
        }

        return draft.WithPlace(place.With([.. place.Variants.Select(Again)], place.Base), draft.Steps);
    }

    /// <summary>The row lined up with what is written (<see cref="TryLane"/>), by its own making and that of the row it starts from.</summary>
    public static TryLane Lane(Draft draft, DraftPlace place, TryRow row)
    {
        ArgumentNullException.ThrowIfNull(row);
        DraftVariant? start = row.Recipe is { } recipe ? draft.Variants.FirstOrDefault(variant => variant.Id == recipe.From) : row.Variant;
        bool ownBars = row.Recipe?.Rhythm is TryRhythm.Longer or TryRhythm.Shorter or TryRhythm.OtherMeter;
        bool remeasured = row.Recipe is { Rhythm: TryRhythm.OtherMeter } made && StartOf(draft, place, made.From) is { } from && TryFit.SameBars(from, place.BaseVariant.Music);
        return TryLane.Of(place.BaseVariant, row.Music, accompaniment: !ownBars && start?.MadeBy(TryLane.AccompanimentParam) is not null, remeasured);
    }

    /// <summary>How the notes of a try moved to another key or octave are written: as the notes they were, by the interval's letters (<see cref="DraftMusic.Spelling"/>); null for any other variant.</summary>
    public static TransposedSpelling? SpellingOf(Draft draft, string variantId)
    {
        ArgumentNullException.ThrowIfNull(draft);
        if (draft.Places.FirstOrDefault(each => each.Find(variantId) is not null) is not { } place || place.Find(variantId) is not { } variant
            || TryRecipe.Of(variant) is not { } recipe || (12 * recipe.Octave) + recipe.Semitones is not (var by and not 0) || StartOf(draft, place, recipe.From) is not { } start)
        {
            return null;
        }

        SourceMusic music = variant.Music;
        int unstated = MusicalKey.WorkedOut(Transcribed.AreHeard(start.Notes), start.Keys, start.Notes)?.Fifths ?? 0;
        IEnumerable<(Tick, int, int, int)> sections = start.Keys.Count > 0
            ? start.Keys.Zip(music.Keys, (was, now) => (now.At, was.Fifths, now.Fifths, by))
            : [(Tick.Zero, unstated, Transposition.Moved(unstated, recipe.Semitones), by)];
        return Transposition.Spelling(Transposition.WrittenIn(sections, MusicalKey.WorkedOut(Transcribed.AreHeard(music.Notes), music.Keys, music.Notes)));
    }

    private static (Draft Draft, string Try) Put(Draft draft, DraftPlace place, TryRecipe recipe, DateTimeOffset at, IdSource ids, Words words)
    {
        string id = draft.NextVariantId(ids);
        return (draft.With(Made(draft, place, recipe, id, at, words), DraftDrop.Variant, place.Id), id);
    }

    private static DraftVariant Made(Draft draft, DraftPlace place, TryRecipe recipe, string id, DateTimeOffset at, Words words)
    {
        SourceMusic start = StartOf(draft, place, recipe.From)
            ?? throw new InvalidOperationException(words.T("What this try was made from is no longer in the draft.", "В черновике больше нет того, из чего сделана эта проба."));
        DraftSource written = place.BaseVariant.From;
        return new DraftVariant(id, at, new DraftSource(written.Notes, written.Span) { Project = written.Project, Part = written.Part }, recipe.Provenance(at), TryMusic.Of(start, recipe, words));
    }

    /// <summary>The music a try starts from: a variant of the draft, on the shelf or in another place now too, or the result of the place's steps; null when it is gone.</summary>
    private static SourceMusic? StartOf(Draft draft, DraftPlace place, string from) =>
        from == TryRecipe.Result ? draft.ResultOf(place.Id).Music : draft.Variants.FirstOrDefault(variant => variant.Id == from)?.Music;

    private static string RowOf(Draft draft, DraftPlace place, string row) =>
        row == place.Base || Rows(draft, place).Any(each => each.Id == row) ? row : throw new KeyNotFoundException($"The place {place.Id} has no row {row}.");

    private static DraftPlace PlaceOf(Draft draft, string id)
    {
        ArgumentNullException.ThrowIfNull(draft);
        return draft.FindPlace(id) ?? throw new KeyNotFoundException($"The draft has no place {id}.");
    }

    private static bool Same(SourceMusic one, SourceMusic other) => TryFit.SameBars(one, other)
        && one.Notes.Select(static note => (note.Span, note.Pitch.MidiNumber)).SequenceEqual(other.Notes.Select(static note => (note.Span, note.Pitch.MidiNumber)));

    private static InvalidOperationException Later(Words words) =>
        new(words.T("This try was made by a newer build: it can be heard, not changed here.", "Эта проба сделана в более новой сборке: её можно слушать, но изменить здесь нельзя."));
}