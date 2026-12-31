using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A note of a try the musician changed by hand (<see cref="TryNotes.Changed"/>).</summary>
/// <param name="Was">The note as it was before, moved as the try is; null for a note added.</param>
/// <param name="Removed">Whether it was taken out.</param>
internal sealed record TryNoteChange(string Id, Note? Was, bool Removed);

/// <summary>
/// «Править ноты руками» (brief 4.10.6, canvas B-31): the notes of a try changed one by one, each change an edit in the
/// try's recipe (<see cref="TryRecipe.Edits"/>). They are laid over the pattern and the rhythm, before the try is moved, so
/// a pitch asked for or shown is that of the edit moved by <see cref="TryRecipe.MovedBy"/>. A change of the pattern or the
/// rhythm these notes would not survive is refused, never lost without a word. Pure.
/// </summary>
/// <param name="Before">The music the edits are laid over (<see cref="TryMusic.BeforeEdits"/>).</param>
internal sealed record TryNotes(TryRecipe Recipe, SourceMusic Before, Words Words)
{
    /// <summary>The notes of the row whose changes are <paramref name="recipe"/>, over <paramref name="start"/>.</summary>
    /// <exception cref="InvalidOperationException">Notes that cannot be changed one by one, its message the musician's.</exception>
    public static TryNotes Of(TryRecipe recipe, SourceMusic start, Words words) => recipe.RhythmOnly
        ? throw new InvalidOperationException(words.T("Only the rhythm is left in this try. To change its notes, turn off “Rhythm only”.", "В этой пробе оставлен только ритм. Чтобы править ноты, выключите «Только ритм»."))
        : new TryNotes(recipe, TryMusic.BeforeEdits(start, recipe, words), words);

    /// <summary>The notes of the <paramref name="music"/> with the <paramref name="edits"/>, every one laid on the note it was made for.</summary>
    /// <exception cref="InvalidOperationException">One of them has no such note any more or lies past the music's end, its message the musician's.</exception>
    public static IReadOnlyList<Note> Laid(SourceMusic music, NoteEditLog edits, Words words)
    {
        EditsApplied laid = edits.ApplyEach(music.Notes);
        HashSet<string> edited = [.. edits.EditedIds];
        return laid.AllFit && !laid.Notes.Any(note => note.Span.Onset >= music.End && edited.Contains(note.Id)) ? laid.Notes : throw Lost(words);
    }

    /// <summary>Checks that the notes put in by hand keep their place in the bar when <paramref name="was"/> becomes <paramref name="now"/>: another pace of the bars would leave them at another beat.</summary>
    /// <exception cref="InvalidOperationException">They would not, its message the musician's.</exception>
    public static void Keep(TryRecipe was, TryRecipe now, Words words)
    {
        if (now.Edits == was.Edits && Pace(now.Rhythm) != Pace(was.Rhythm)
            && was.Edits.Edits.Where(static edit => edit.IsAddition).Any(added => was.Edits.Edits.Last(edit => edit.NoteId == added.NoteId).After is not null))
        {
            throw Lost(words);
        }
    }

    private static int Pace(TryRhythm rhythm) => rhythm switch { TryRhythm.Longer => -1, TryRhythm.Shorter => 1, _ => 0 };

    private static InvalidOperationException Lost(Words words) => new(words.T(
        "It would change notes you have changed by hand. Undo those changes, or do it in a new try.",
        "Это затронет ноты, которые вы изменили руками. Отмените те правки или сделайте это в новой пробе."));

    /// <summary>What is not as it was, in the order it was first changed: a note put back where it was is not changed.</summary>
    public IReadOnlyList<TryNoteChange> Changed()
    {
        Dictionary<string, Note> was = Before.Notes.ToDictionary(static note => note.Id, StringComparer.Ordinal);
        Dictionary<string, Note> now = Now().ToDictionary(static note => note.Id, StringComparer.Ordinal);
        return [.. Recipe.Edits.EditedIds
            .Select(id => (Id: id, Was: was.GetValueOrDefault(id), Now: now.GetValueOrDefault(id)))
            .Where(static each => (each.Was is { } before ? NoteValues.Of(before) : (NoteValues?)null) != (each.Now is { } now ? NoteValues.Of(now) : null))
            .Select(each => new TryNoteChange(each.Id, each.Was is { } before ? before with { Pitch = new Pitch(Math.Clamp(before.Pitch.MidiNumber + Recipe.MovedBy, 0, Pitch.MaxMidiNumber)) } : null, each.Now is null))];
    }

    /// <summary>The note <paramref name="id"/> with another pitch (as the try sounds), onset or length, each kept when null.</summary>
    /// <exception cref="ArgumentException">The try has no such note.</exception>
    /// <exception cref="InvalidOperationException">It would leave the keyboard or the place, its message the musician's.</exception>
    public NoteEditLog Change(string id, int? pitch, long? onset, long? length)
    {
        Note note = Now().FirstOrDefault(each => each.Id == id) ?? throw new ArgumentException($"The try has no note {id}.", nameof(id));
        TickSpan span = Inside(onset ?? note.Span.Onset.Value, length ?? note.Span.Duration,
            Before.Notes.FirstOrDefault(each => each.Id == id) is { } was && was.Span.End > note.Span.End ? was.Span.End : note.Span.End);
        return Recipe.Edits.Change(Before.Notes, id, new NoteValues(pitch is { } to ? Unmoved(to) : note.Pitch, span, note.Velocity));
    }

    /// <summary>The note <paramref name="id"/> taken out.</summary>
    /// <exception cref="ArgumentException">The try has no such note.</exception>
    public NoteEditLog Remove(string id) => Recipe.Edits.Remove(Before.Notes, id);

    /// <summary>
    /// A note put in at <paramref name="onset"/>, as loud as the one nearest to it and in its hand; without a
    /// <paramref name="pitch"/> on the first key above the highest note that sounds nearest in time that is free there.
    /// </summary>
    /// <exception cref="InvalidOperationException">As <see cref="Change"/>.</exception>
    public NoteEditLog Add(int? pitch, long onset, long length, out string id)
    {
        IReadOnlyList<Note> notes = Now();
        TickSpan span = Inside(onset, length, Tick.Zero);
        Pitch at = pitch is { } asked ? Unmoved(asked) : Free(notes, span);
        Note? near = NoteEditLog.NearestTo(notes, at.MidiNumber, onset);
        return Recipe.Edits.Add(Before.Notes, new NoteValues(at, span, near?.Velocity ?? DefaultVelocity), near?.Track ?? 0, near?.Hand?.Value, out id);
    }

    /// <summary>
    /// A note one <paramref name="step"/> long put in under <paramref name="at"/>, as <see cref="Add"/> puts one: from the last line of the step at or before it,
    /// counted from the bar's start (a pickup's from its end, as in the full bar it is part of), and no further than the place goes.
    /// </summary>
    public NoteEditLog AddOnStep(long at, long step, out string id)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(step);
        long inside = Math.Clamp(at, 0, Before.End.Value - 1);
        AssemblyBar bar = Before.Bars.Last(bar => bar.Span.Onset.Value <= inside);
        long start = bar.Span.Onset.Value;
        long first = start + (start == 0 && bar.IsShort ? bar.Span.Duration % step : 0);
        long onset = inside < first ? start : first + ((inside - first) / step * step);
        return Add(null, onset, Math.Min(step, Before.End.Value - onset), out id);
    }

    /// <summary>The loudness of a note put into a try with no notes left.</summary>
    private const int DefaultVelocity = 80;

    private IReadOnlyList<Note> Now() => Laid(Before, Recipe.Edits, Words);

    private Pitch Free(IReadOnlyList<Note> notes, TickSpan span)
    {
        int from = notes.Count == 0 ? StaffHands.MiddleC
            : notes.GroupBy(note => note.Span.Contains(span.Onset) ? 0 : Math.Abs(note.Span.Onset.Value - span.Onset.Value)).MinBy(static group => group.Key)!.Max(static note => note.Pitch.MidiNumber);
        HashSet<int> taken = [.. notes.Where(note => note.Span.Overlaps(span)).Select(static note => note.Pitch.MidiNumber)];
        int highest = OperationRules.HighestPitch - Math.Max(0, Recipe.MovedBy);
        IEnumerable<int> keys = [.. Enumerable.Range(from, Math.Max(0, highest - from + 1)), .. Enumerable.Range(0, from).Reverse()];
        return Unmoved(keys.First(key => !taken.Contains(key)) + Recipe.MovedBy);
    }

    /// <summary>The pitch that sounds as <paramref name="shown"/> once the try is moved.</summary>
    private Pitch Unmoved(int shown) =>
        shown is >= OperationRules.LowestPitch and <= OperationRules.HighestPitch && shown - Recipe.MovedBy is >= 0 and <= Pitch.MaxMidiNumber and var pitch
            ? new Pitch(pitch)
            : throw TryMusic.OffKeyboard(Words);

    /// <summary>The span asked for: inside the place, but a note that sounded past its end already, until <paramref name="was"/> now or as written, may go on doing so.</summary>
    private TickSpan Inside(long onset, long length, Tick was) =>
        length <= 0 ? throw new ArgumentOutOfRangeException(nameof(length), length, "A note lasts.")
        : onset < 0 || onset >= Before.End.Value || onset + length > Math.Max(Before.End.Value, was.Value)
            ? throw new InvalidOperationException(Words.T("A note would leave this place.", "Нота вышла бы за края этого места."))
            : new TickSpan(new Tick(onset), length);
}