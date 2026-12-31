using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The music of a try (<see cref="TryRecipe"/>): the row it starts from with every change laid over it, always in one order,
/// so the same changes give the same notes in whatever order they were chosen: the accompaniment built in its place, the ornaments left out, the pattern, read
/// against the harmony as written, then the rhythm, the notes changed by hand, each hand on one pitch, then the octave and the key. Pure; what cannot be done there is refused in the musician's words.
/// </summary>
internal static class TryMusic
{
    /// <exception cref="InvalidOperationException">A change these notes cannot take, its message the musician's.</exception>
    public static SourceMusic Of(SourceMusic start, TryRecipe recipe, Words words)
    {
        ArgumentNullException.ThrowIfNull(start);
        ArgumentNullException.ThrowIfNull(recipe);
        SourceMusic music = BeforeEdits(start, recipe, words);
        music = music with { Notes = TryNotes.Laid(music, recipe.Edits, words) };
        music = recipe.RhythmOnly ? music with { Notes = TryRhythmOnly.Of(music.Notes, words) } : music;
        music = Moved(music, recipe, words);
        return music with { Notes = [.. music.Notes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)] };
    }

    /// <summary>What the changes of <paramref name="recipe"/> are laid over: the accompaniment it is built as, else the row it starts from.</summary>
    /// <exception cref="InvalidOperationException">As <see cref="Accompaniment.Of"/>.</exception>
    public static SourceMusic Base(SourceMusic start, TryRecipe recipe, Words words) =>
        recipe.Accompaniment is { } accompaniment ? Accompaniment.Of(start, accompaniment, words) : start;

    /// <summary>The music the notes changed by hand are laid over: the accompaniment, the ornaments, the pattern and the rhythm of the try.</summary>
    /// <exception cref="InvalidOperationException">As <see cref="Of"/>.</exception>
    internal static SourceMusic BeforeEdits(SourceMusic start, TryRecipe recipe, Words words)
    {
        start = Base(start, recipe, words);
        SourceMusic music = recipe.Ornaments ? start : start with { Notes = TryOrnaments.Without(start, words) };
        return InRhythm(music with { Notes = Patterned(music, recipe, words) }, recipe, words);
    }

    private static IReadOnlyList<Note> Patterned(SourceMusic start, TryRecipe recipe, Words words)
    {
        TryPattern pattern = recipe.Pattern;
        if (pattern == TryPattern.AsWritten)
        {
            return start.Notes;
        }

        VariationContext context = Context(start, words);
        if (pattern == TryPattern.Simpler)
        {
            return Simpler(start.Notes, context);
        }

        Note[] left = LeftHandOf(start.Notes);
        if (left.Length == 0)
        {
            throw Refused(TryLabels.Pattern(pattern, words), words.T("the left hand plays nothing here", "левая рука здесь не играет"), words);
        }

        IReadOnlyList<Note> changed = pattern switch
        {
            TryPattern.LeftChords => LeftChords(start.Notes, left, context),
            TryPattern.BassOctaves => TryBass.Octaves(start, recipe.Figures),
            _ => TryBass.Single(start, recipe.Figures),
        };
        return TryLane.SameNotes(start.Notes, changed) ? throw Refused(TryLabels.Pattern(pattern, words), pattern == TryPattern.BassSingle
                ? words.T("the bass is one note at a time here already", "бас здесь и так одной нотой")
                : words.T("it is written so already", "здесь уже так написано"), words)
            : OperationRules.Check(start.Notes, changed, words).Violation is { } violation ? throw Refused(TryLabels.Pattern(pattern, words), words.T($"it {violation}", violation), words)
            : changed;
    }

    private static Note[] LeftHandOf(IReadOnlyList<Note> notes)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        return [.. notes.Where(note => hands[note.Id] == Hand.Left)];
    }

    /// <summary>The lowest level of V6 that changes something here: a hand playing one note at a time has no inner voice to leave out, but a bass to thin. What its even notes round past the place's end goes.</summary>
    private static IReadOnlyList<Note> Simpler(IReadOnlyList<Note> notes, VariationContext context)
    {
        SimplifyParameters level = Enumerable.Range(SimplifyParameters.MinLevel, SimplifyParameters.MaxLevel)
            .Select(static each => new SimplifyParameters(each))
            .FirstOrDefault(each => Simplify.Instance.UnavailableReason(notes, context, each) is null) ?? new SimplifyParameters(SimplifyParameters.MaxLevel);
        Dictionary<string, Tick> written = notes.ToDictionary(static note => note.Id, static note => note.Span.End, StringComparer.Ordinal);
        Tick end = context.Span.End;
        return [.. Simplify.Instance.Apply(notes, context, level).Notes
            .Where(note => note.Span.Onset < end)
            .Select(note => note.Span.End <= end || (written.TryGetValue(note.Id, out Tick until) && until > end) ? note
                : note with { Span = TickSpan.FromBounds(note.Span.Onset, end) })];
    }

    /// <summary>What the left hand plays in each bar struck together as one chord held for the bar (V2's held chord, over the hand and not the accompaniment, which the right hand may share), a note tied over the bar line in each bar it sounds in.</summary>
    private static IReadOnlyList<Note> LeftChords(IReadOnlyList<Note> notes, Note[] left, VariationContext context) =>
        [.. notes.Except(left), .. AccompanimentPattern.HeldChords([.. left.SelectMany(note => InItsBars(note, context.Beats, context.Span.End))], context)];

    /// <summary>The note, and what of it sounds in each later bar of the place for a beat or more: a release a little past the bar line is no note of the next bar.</summary>
    private static IEnumerable<Note> InItsBars(Note note, MeterMap meter, Tick end)
    {
        yield return note;
        for (Bar bar = meter.BarAt(note.Span.Onset); bar.Span.End < note.Span.End && bar.Span.End < end;)
        {
            bar = meter.BarAt(bar.Span.End);
            if (note.Span.End.Value - bar.Span.Onset.Value >= Math.Min(meter.SignatureAt(bar.Span.Onset).BeatTicks, bar.Span.Duration))
            {
                yield return note with { Id = $"{note.Id}~{bar.Number}", Span = TickSpan.FromBounds(bar.Span.Onset, note.Span.End) };
            }
        }
    }

    private static SourceMusic InRhythm(SourceMusic music, TryRecipe recipe, Words words) => recipe.Rhythm switch
    {
        TryRhythm.Dotted or TryRhythm.Swing or TryRhythm.Straight => music with { Notes = TryPairs.Of(music, recipe.Rhythm, words) },
        TryRhythm.Earlier or TryRhythm.Later => music with { Notes = TryShift.Of(music, recipe.Rhythm == TryRhythm.Earlier) },
        TryRhythm.Longer => Scaled(music, RhythmReshapeKind.HalfTime, TryBars.Longer(music.Bars), static at => new Tick(at.Value * 2), words),
        TryRhythm.Shorter => music.Bars.Any(static bar => bar.Span.Duration % 2 != 0)
            ? throw Refused(TryLabels.Rhythm(TryRhythm.Shorter, words), words.T("a bar here cannot be halved", "такт здесь не делится пополам"), words)
            : Scaled(music, RhythmReshapeKind.DoubleTime, TryBars.Shorter(music.Bars), static at => new Tick(at.Value / 2), words),
        TryRhythm.OtherMeter when recipe.Meter is { } meter => music with { Bars = TryBars.InMeter(music, meter) },
        TryRhythm.OtherMeter => throw new ArgumentException("Another meter names its time signature.", nameof(recipe)),
        _ => music,
    };

    private static SourceMusic Scaled(SourceMusic music, RhythmReshapeKind kind, IReadOnlyList<AssemblyBar> bars, Func<Tick, Tick> at, Words words)
    {
        var parameters = new RhythmReshapeParameters(kind);
        VariationContext context = Context(music, words);
        return RhythmReshape.Instance.UnavailableReason(music.Notes, context, parameters) is { } reason
            ? throw new InvalidOperationException(reason)
            : new SourceMusic(
                RhythmReshape.Instance.Apply(music.Notes, context, parameters).Notes,
                bars,
                [.. music.Tempos.Select(tempo => tempo with { At = at(tempo.At) })],
                [.. music.Keys.Select(key => key with { At = at(key.At) })]);
    }

    /// <summary>The notes moved by the octaves and the semitones together, the keys by the semitones (<see cref="Transposition"/>).</summary>
    private static SourceMusic Moved(SourceMusic music, TryRecipe recipe, Words words)
    {
        int by = recipe.MovedBy;
        return by != 0 && music.Notes.Any(note => note.Pitch.MidiNumber + by is < OperationRules.LowestPitch or > OperationRules.HighestPitch)
            ? throw OffKeyboard(words)
            : music with
            {
                Notes = [.. Transposition.Moved(music.Notes, by)],
                Keys = [.. music.Keys.Select(key => key with { Fifths = Transposition.Moved(key.Fifths, recipe.Semitones) })],
            };
    }

    internal static InvalidOperationException OffKeyboard(Words words) =>
        new(words.T("A note would leave the piano's keyboard.", "Нота вышла бы за клавиатуру фортепиано."));

    private static VariationContext Context(SourceMusic music, Words words) =>
        new(new TickSpan(Tick.Zero, Math.Max(1, music.End.Value)), new HashSet<KeepProperty>(), Key: KeyOf(music), Meter: music.Meter, Words: words);

    /// <summary>The key at the start, as its source states it, else the one its notes fit; null without notes.</summary>
    internal static MusicalKey? KeyOf(SourceMusic music) =>
        KeySignature.InForce(music.Keys, Tick.Zero) is { } key ? DraftBridges.KeyOf(key) : MusicalKey.OfHeard(music.Notes);

    internal static TryRefusedException Refused(string change, string why, Words words) =>
        new(words.T($"“{change}” does not suit this place: {why}.", $"Для этого места «{change}» не подходит: {why}."), change, why);
}

/// <summary>A change these notes cannot take: the whole sentence, and <see cref="Why"/> alone for the row that names <see cref="Change"/> itself.</summary>
internal sealed class TryRefusedException(string message, string change, string why) : InvalidOperationException(message)
{
    public string Change { get; } = change;

    public string Why { get; } = why;
}