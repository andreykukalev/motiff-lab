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
        TryRecipe now = Settled(draft, place, change(was));
        TryNotes.Keep(was, now, words);
        if (now == was)
        {
            return (draft, variant.Id);
        }

        DraftVariant made = Made(draft, place, now, variant.Id, variant.AddedAt, words, variant);
        return (draft.WithPlace(place.With([.. place.Variants.Select(each => each.Id == variant.Id ? made : each)], place.Base), draft.Steps), variant.Id);
    }

    /// <summary>
    /// «Новая проба»: a copy of the row <paramref name="row"/> with <paramref name="change"/>, at the end: a try's with its
    /// changes and without its name and the assistant's mark, what is written as it is. The first copy in a place that has only what is written
    /// brings in the «Проба 1» already seen there too.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    /// <exception cref="InvalidOperationException">As <see cref="Changed"/>.</exception>
    public static (Draft Draft, string Try) Copied(Draft draft, string placeId, string row, Func<TryRecipe, TryRecipe> change, DateTimeOffset at, IdSource ids, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant? copied = place.Find(row) is { } variant && TryRecipe.IsTry(variant) ? variant : null;
        TryRecipe recipe = copied is not null
            ? (TryRecipe.Of(copied) ?? throw Later(words)) with { Name = null, Assistant = false }
            : new TryRecipe(RowOf(draft, place, row));
        if (Rows(draft, place) is [var only] && only.Id == place.Base)
        {
            draft = Put(draft, place, only.Recipe!, at, ids, words).Draft;
            place = PlaceOf(draft, placeId);
        }

        TryRecipe changed = change(recipe);
        TryNotes.Keep(recipe, changed, words);
        return Put(draft, place, changed, at, ids, words, copied);
    }

    /// <summary>
    /// The draft with the row <paramref name="row"/> kept in it, and its id: a «Проба 1» not changed yet comes into the draft, so
    /// that what stands in the piece is a try, and its next change changes it there; any other row is there already.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    public static (Draft Draft, string Try) Kept(Draft draft, string placeId, string row, DateTimeOffset at, IdSource ids, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        TryRow kept = Rows(draft, place).FirstOrDefault(each => each.Id == row) ?? throw new KeyNotFoundException($"The place {placeId} has no try {row}.");
        return row == place.Base ? Put(draft, place, kept.Recipe!, at, ids, words) : (draft, row);
    }

    /// <summary>The draft with what <see cref="Copied"/> would put as a last row of the id <see cref="TryRecipe.Offer"/>: to be shown and heard, never kept.</summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    /// <exception cref="InvalidOperationException">As <see cref="Changed"/>.</exception>
    public static Draft Offered(Draft draft, string placeId, string row, Func<TryRecipe, TryRecipe> change, DateTimeOffset at, IdSource ids, Words words)
    {
        (Draft copied, string id) = Copied(draft, placeId, row, change, at, ids, words);
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant made = PlaceOf(copied, placeId).Find(id)!;
        return draft.WithPlace(place.With([.. place.Variants, new DraftVariant(TryRecipe.Offer, made.AddedAt, made.From, made.Provenance, made.Music)], place.Base), draft.Steps);
    }

    /// <summary>Whether the row <paramref name="row"/> can be taken away: not what is written (nor a «Проба 1» not changed yet), nor what the steps of an older draft's journal made.</summary>
    public static bool IsRemovable(DraftPlace place, string row) => row != TryRecipe.Result && row != place.Base;

    /// <summary>
    /// The place without the row <paramref name="row"/>. A try goes: no other needs it, as a copy of a try starts from the row
    /// the try started from. Any other row may be what a try starts from, and an older draft's copy is found nowhere else, so
    /// it goes to the draft's shelf (<see cref="Draft.Placed"/>).
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or variant in it.</exception>
    /// <exception cref="InvalidOperationException">What is written, or what an older draft's steps made of it (<see cref="IsRemovable"/>), its message the musician's.</exception>
    public static Draft Without(Draft draft, string placeId, string row, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        if (!IsRemovable(place, row))
        {
            throw new InvalidOperationException(words.T("This is the draft's own music: it goes only with the draft.", "Это музыка самого черновика: её убирают только вместе с ним."));
        }

        DraftVariant variant = place.Find(row) ?? throw new KeyNotFoundException($"The place {placeId} has no variant {row}.");
        return TryRecipe.IsTry(variant)
            ? draft.WithPlace(place.With([.. place.Variants.Where(each => each.Id != row)], place.Base), [.. draft.Steps.Except(draft.StepsNaming(row))])
            : draft.Placed(row, DraftDrop.Shelf, null);
    }

    /// <summary>
    /// The draft with the tries of the place made again over its base cut again (<see cref="PlaceLength.Resized"/>), so they
    /// keep standing bar under bar with it; one whose change the new notes cannot take, or which the draft as it was
    /// (<paramref name="was"/>) would no longer give (<see cref="Stands"/>), keeps the music it had.
    /// </summary>
    public static Draft Rebuilt(Draft draft, string placeId, Draft was)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant Again(DraftVariant variant)
        {
            if (variant.Id == place.Base || TryRecipe.Of(variant) is not { } recipe || (recipe.From != place.Base && !(recipe.From == TryRecipe.Result && Stands(was, PlaceOf(was, placeId), variant))))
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
        bool ownBars = row.Recipe?.Rhythm is TryRhythm.Longer or TryRhythm.Shorter or TryRhythm.OtherMeter;
        bool accompaniment = row.Recipe?.Accompaniment is not null;
        bool remeasured = !accompaniment && row.Recipe is { Rhythm: TryRhythm.OtherMeter } made && StartOf(draft, place, made.From) is { } from && TryFit.SameBars(from, place.BaseVariant.Music);
        return TryLane.Of(place.BaseVariant, row.Music, accompaniment && !ownBars, remeasured);
    }

    /// <summary>
    /// How the notes of a try are written: as those of the row it starts from, moved by the interval's letters
    /// (<see cref="DraftMusic.Spelling"/>), what an older draft's steps moved before it too; null, its own key
    /// spelling it, for any other variant, where nothing was moved and where those steps went since (<see cref="Stands"/>).
    /// </summary>
    public static TransposedSpelling? SpellingOf(Draft draft, string variantId)
    {
        ArgumentNullException.ThrowIfNull(draft);
        return draft.Places.FirstOrDefault(each => each.Find(variantId) is not null) is { } place && Moved(draft, place, variantId) is { Count: > 0 } sections
            ? Transposition.Spelling(sections)
            : null;
    }

    /// <summary>
    /// The sections of the row <paramref name="row"/> of the place as <see cref="SpellingOf"/> writes it, in the row's ticks from
    /// 0: the key its notes were written in, the one they are written in now and how far they moved; none where nothing moved.
    /// </summary>
    public static IReadOnlyList<(Tick At, int Original, int Written, int Semitones)> Moved(Draft draft, DraftPlace place, string row)
    {
        IEnumerable<(Tick At, int Original, int Written, int Semitones)> sections;
        SourceMusic music;
        if (row == TryRecipe.Result)
        {
            PlaceResult result = draft.ResultOf(place.Id);
            (sections, music) = (result.Spelled, result.Music);
        }
        else if (place.Find(row) is { } variant && TryRecipe.Of(variant) is { } recipe && StartOf(draft, place, recipe.From) is { } start
            && (recipe.From != TryRecipe.Result || Stands(draft, place, variant)))
        {
            music = variant.Music;
            sections = (recipe.From == TryRecipe.Result ? draft.ResultOf(place.Id).Spelled : AsWritten(start)).Select((section, index) => section with
            {
                At = index < music.Keys.Count ? music.Keys[index].At : section.At,
                Written = index < music.Keys.Count ? music.Keys[index].Fifths : Transposition.Moved(section.Written, recipe.Semitones),
                Semitones = section.Semitones + recipe.MovedBy,
            });
        }
        else
        {
            return [];
        }

        (Tick At, int Original, int Written, int Semitones)[] moved = [.. Transposition.WrittenIn(sections, MusicalKey.WorkedOut(Transcribed.AreHeard(music.Notes), music.Keys, music.Notes))];
        return moved.All(static section => section.Semitones == 0) ? [] : moved;
    }

    private static IEnumerable<(Tick At, int Original, int Written, int Semitones)> AsWritten(SourceMusic music)
    {
        int unstated = MusicalKey.WorkedOut(Transcribed.AreHeard(music.Notes), music.Keys, music.Notes)?.Fifths ?? 0;
        return music.Keys.Count > 0 ? music.Keys.Select(static key => (key.At, key.Fifths, key.Fifths, 0)) : [(Tick.Zero, unstated, unstated, 0)];
    }

    private static (Draft Draft, string Try) Put(Draft draft, DraftPlace place, TryRecipe recipe, DateTimeOffset at, IdSource ids, Words words, DraftVariant? copied = null)
    {
        string id = draft.NextVariantId(ids);
        return (draft.With(Made(draft, place, Settled(draft, place, recipe), id, at, words, copied), DraftDrop.Variant, place.Id), id);
    }

    /// <summary>The meter the notes are in already is no other meter.</summary>
    private static TryRecipe Settled(Draft draft, DraftPlace place, TryRecipe recipe) =>
        recipe.Meter is { } meter && StartOf(draft, place, recipe.From) is { } start && TryMusic.Base(start, recipe, Words.English).Bars.All(bar => bar.Signature == meter) ? recipe with { Rhythm = TryRhythm.AsWritten, Meter = null } : recipe;

    /// <summary>The try of <paramref name="recipe"/>, made anew from the row it starts from; the music of <paramref name="before"/>, the try it is or copies, where nothing but the name or the assistant's mark is changed.</summary>
    private static DraftVariant Made(Draft draft, DraftPlace place, TryRecipe recipe, string id, DateTimeOffset at, Words words, DraftVariant? before = null)
    {
        DraftSource written = place.BaseVariant.From;
        SourceMusic music = before is not null && TryRecipe.Of(before) is { } was && was with { Name = recipe.Name, Assistant = recipe.Assistant } == recipe
            ? before.Music
            : TryMusic.Of(Start(draft, place, recipe, before, words), recipe, words);
        return new DraftVariant(id, at, new DraftSource(written.Notes, written.Span) { Project = written.Project, Part = written.Part }, recipe.Provenance(at), music);
    }

    /// <summary>
    /// What a change of the row <paramref name="row"/> would be laid over: its own changes, or none for a row a change makes
    /// a new try from, and the music they start from.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No such place or row.</exception>
    /// <exception cref="InvalidOperationException">A try no change can be made of any more, its message the musician's.</exception>
    public static (TryRecipe Recipe, SourceMusic Start) Changing(Draft draft, string placeId, string row, Words words)
    {
        DraftPlace place = PlaceOf(draft, placeId);
        DraftVariant? made = place.Find(row) is { } variant && TryRecipe.IsTry(variant) ? variant : null;
        TryRecipe recipe = made is null ? new TryRecipe(RowOf(draft, place, row)) : TryRecipe.Of(made) ?? throw Later(words);
        return (recipe, Start(draft, place, recipe, made, words));
    }

    /// <summary>The music the changes of <paramref name="recipe"/> are laid over, for the try <paramref name="before"/> they were made for so far, if any.</summary>
    private static SourceMusic Start(Draft draft, DraftPlace place, TryRecipe recipe, DraftVariant? before, Words words)
    {
        SourceMusic start = StartOf(draft, place, recipe.From)
            ?? throw new InvalidOperationException(words.T("What this try was made from is no longer in the draft.", "В черновике больше нет того, из чего сделана эта проба."));
        return recipe.From != TryRecipe.Result || before is null || Stands(draft, place, before)
            ? start
            : throw new InvalidOperationException(words.T(
                "What this try was made from has changed since. It can be played, named and copied as it is; to change more, start a new try.",
                "То, из чего сделана эта проба, с тех пор изменилось. Её можно играть, назвать и скопировать как есть, а для новых изменений начните новую пробу."));
    }

    /// <summary>
    /// Whether the try's changes still give its music. What an older draft's steps made is worked out and not kept, so a
    /// step taken back since, or gone with the variant it named, would go out of the try without a word at its next change.
    /// </summary>
    private static bool Stands(Draft draft, DraftPlace place, DraftVariant made)
    {
        try
        {
            return TryRecipe.Of(made) is { } recipe && StartOf(draft, place, recipe.From) is { } start && Same(TryMusic.Of(start, recipe, Words.English), made.Music);
        }
        catch (InvalidOperationException)
        {
            return false;
        }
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

    /// <summary>Whether two rows are the same music: bars, notes and tempo.</summary>
    internal static bool Same(SourceMusic one, SourceMusic other) =>
        TryFit.SameBars(one, other) && TryLane.SameNotes(one.Notes, other.Notes)
        && one.Tempos.Select(static tempo => (tempo.At, tempo.MicrosecondsPerQuarter)).SequenceEqual(other.Tempos.Select(static tempo => (tempo.At, tempo.MicrosecondsPerQuarter)));

    private static InvalidOperationException Later(Words words) =>
        new(words.T("This try was made by a newer build: it can be heard, not changed here.", "Эта проба сделана в более новой сборке: её можно слушать, но изменить здесь нельзя."));
}