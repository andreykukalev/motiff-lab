using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The music of a try (<see cref="TryRecipe"/>): the row it starts from with every change laid over it, always in one order,
/// so the same changes give the same notes in whatever order they were chosen: the pattern, read against the harmony as
/// written, then the rhythm, then the octave and the key. Pure; what cannot be done there is refused in the musician's words.
/// </summary>
internal static class TryMusic
{
    /// <summary>The fewest even notes in a row that take a dotted rhythm: two pairs.</summary>
    private const int EvenNotes = 4;

    private const long Quarter = CanonicalTime.TicksPerQuarter;

    /// <exception cref="InvalidOperationException">A change these notes cannot take, its message the musician's.</exception>
    public static SourceMusic Of(SourceMusic start, TryRecipe recipe, Words words)
    {
        ArgumentNullException.ThrowIfNull(start);
        ArgumentNullException.ThrowIfNull(recipe);
        SourceMusic music = InRhythm(start with { Notes = Patterned(start, recipe.Pattern, words) }, recipe, words);
        music = Moved(music, recipe, words);
        return music with { Notes = [.. music.Notes.OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)] };
    }

    private static IReadOnlyList<Note> Patterned(SourceMusic start, TryPattern pattern, Words words)
    {
        if (pattern == TryPattern.AsWritten)
        {
            return start.Notes;
        }

        VariationContext context = Context(start, words);
        if (pattern == TryPattern.Simpler)
        {
            return Simpler(start.Notes, context);
        }

        IReadOnlyList<Note> changed = pattern == TryPattern.LeftChords ? LeftChords(start.Notes, context) : Bass(start.Notes, context, octaves: pattern == TryPattern.BassOctaves);
        if (TryLane.SameNotes(start.Notes, changed))
        {
            throw Refused(TryLabels.Pattern(pattern, words), words.T("it is written so already", "здесь и так так написано"), words);
        }

        return OperationRules.Check(start.Notes, changed, words).Violation is { } violation
            ? throw Refused(TryLabels.Pattern(pattern, words), words.T($"it {violation}", violation), words)
            : changed;
    }

    /// <summary>The lowest level of V6 that changes something here: a hand playing one note at a time has no inner voice to leave out, but a bass to thin.</summary>
    private static IReadOnlyList<Note> Simpler(IReadOnlyList<Note> notes, VariationContext context)
    {
        SimplifyParameters level = Enumerable.Range(SimplifyParameters.MinLevel, SimplifyParameters.MaxLevel)
            .Select(static each => new SimplifyParameters(each))
            .FirstOrDefault(each => Simplify.Instance.UnavailableReason(notes, context, each) is null) ?? new SimplifyParameters(SimplifyParameters.MaxLevel);
        return Simplify.Instance.Apply(notes, context, level).Notes;
    }

    /// <summary>What the left hand plays in each bar struck together as one chord held for the bar (V2's held chord, over the hand and not the accompaniment, which the right hand may share), a note tied over the bar line in each bar it sounds in.</summary>
    private static IReadOnlyList<Note> LeftChords(IReadOnlyList<Note> notes, VariationContext context)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        Note[] left = [.. notes.Where(note => hands[note.Id] == Hand.Left)];
        return left.Length == 0
            ? throw Refused(TryLabels.Pattern(TryPattern.LeftChords, context.Words), SilentLeft(context.Words), context.Words)
            : [.. notes.Except(left), .. AccompanimentPattern.HeldChords([.. left.SelectMany(note => InItsBars(note, context.Beats))], context)];
    }

    /// <summary>The note, and what of it sounds in each later bar for a beat or more: a release a little past the bar line is no note of the next bar.</summary>
    private static IEnumerable<Note> InItsBars(Note note, MeterMap meter)
    {
        yield return note;
        for (Bar bar = meter.BarAt(note.Span.Onset); bar.Span.End < note.Span.End;)
        {
            bar = meter.BarAt(bar.Span.End);
            if (note.Span.End.Value - bar.Span.Onset.Value >= Math.Min(meter.SignatureAt(bar.Span.Onset).BeatTicks, bar.Span.Duration))
            {
                yield return note with { Id = $"{note.Id}~{bar.Number}", Span = TickSpan.FromBounds(bar.Span.Onset, note.Span.End) };
            }
        }
    }

    /// <summary>
    /// The left hand's bass as one note at a time, the root of each chord held under it (V12's roots); in octaves, each
    /// struck with its octave below, or above where the piano ends, unless that note sounds there already.
    /// </summary>
    private static IReadOnlyList<Note> Bass(IReadOnlyList<Note> notes, VariationContext context, bool octaves)
    {
        (IReadOnlyList<Note> old, IReadOnlyList<Note> roots, IReadOnlyList<Note> kept) = BassPattern.LeftHandRoots(notes, context);
        if (roots.Count + kept.Count == 0)
        {
            throw Refused(TryLabels.Pattern(octaves ? TryPattern.BassOctaves : TryPattern.BassSingle, context.Words), SilentLeft(context.Words), context.Words);
        }

        Note[] bass = [.. notes.Except(old), .. roots];
        return !octaves ? bass : [.. bass, .. roots.Concat(kept)
            .Select(static note => note with
            {
                Id = $"{note.Id}~o",
                Pitch = new Pitch(note.Pitch.MidiNumber - 12 >= OperationRules.LowestPitch ? note.Pitch.MidiNumber - 12 : note.Pitch.MidiNumber + 12),
                Source = null,
                Attribution = Attribution.UserEdited,
            })
            .Where(low => !bass.Any(note => note.Pitch == low.Pitch && note.Span.Onset < low.Span.End && note.Span.End > low.Span.Onset))];
    }

    private static string SilentLeft(Words words) => words.T("the left hand plays nothing here", "левая рука здесь не играет");

    private static SourceMusic InRhythm(SourceMusic music, TryRecipe recipe, Words words) => recipe.Rhythm switch
    {
        TryRhythm.Dotted => music with { Notes = Dotted(music, words) },
        TryRhythm.Longer => Scaled(music, RhythmReshapeKind.HalfTime, TryBars.Longer(music.Bars), static at => new Tick(at.Value * 2), words),
        TryRhythm.Shorter => music.Bars.Any(static bar => bar.Span.Duration % 2 != 0)
            ? throw Refused(TryLabels.Rhythm(TryRhythm.Shorter, words), words.T("a bar here cannot be halved", "такт здесь не делится пополам"), words)
            : Scaled(music, RhythmReshapeKind.DoubleTime, TryBars.Shorter(music.Bars), static at => new Tick(at.Value / 2), words),
        TryRhythm.OtherMeter when recipe.Meter is { } meter => music with { Bars = TryBars.InMeter(music, meter) },
        TryRhythm.OtherMeter => throw new ArgumentException("Another meter names its time signature.", nameof(recipe)),
        _ => music,
    };

    /// <summary>
    /// The even notes of one hand in pairs, long and short (V1's dotted), the right hand's, or the left's where the right has
    /// none: only a run of at least two pairs in one bar, so a bar where the hands share one figure stays as written (B-46: in
    /// Für Elise bars 1 and 5 change, the others do not).
    /// </summary>
    private static Note[] Dotted(SourceMusic music, Words words)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        VariationContext context = Context(music, words);
        Note[] even = Even(music.Notes.Where(note => hands[note.Id] == Hand.Right), context.Beats);
        even = even.Length > 0 ? even : Even(music.Notes.Where(note => hands[note.Id] == Hand.Left), context.Beats);
        return even.Length == 0
            ? throw Refused(TryLabels.Rhythm(TryRhythm.Dotted, words), words.T("no hand has four even notes in a row", "ни у одной руки нет четырёх ровных нот подряд"), words)
            : [.. music.Notes.Except(even), .. RhythmReshape.Instance.Apply(even, context, new RhythmReshapeParameters(RhythmReshapeKind.Dotted)).Notes];
    }

    /// <summary>The notes of a hand in its runs of even quarters, eighths or 16ths, each run in one bar, from a pair's place in it, of whole pairs.</summary>
    private static Note[] Even(IEnumerable<Note> hand, MeterMap meter)
    {
        Note[][] struck = [.. hand.GroupBy(static note => note.Span.Onset).OrderBy(static group => group.Key).Select(static group => group.ToArray())];
        List<Note> even = [];
        for (int from = 0; from + 1 < struck.Length;)
        {
            Tick onset = struck[from][0].Span.Onset;
            long step = struck[from + 1][0].Span.Onset.Value - onset.Value;
            MetricPosition at = meter.ToPosition(onset);
            bool starts = step is Quarter or Quarter / 2 or Quarter / 4 && (((at.Beat - 1L) * meter.SignatureAt(onset).BeatTicks) + at.BeatOffset) % (2 * step) == 0;
            Tick barEnd = meter.BarAt(onset).Span.End;
            int count = starts ? 1 + struck.Skip(from + 1).TakeWhile((notes, index) => notes[0].Span.Onset < barEnd && notes[0].Span.Onset.Value == onset.Value + ((index + 1) * step)).Count() : 0;
            if (count > 0 && from + count < struck.Length && struck[from + count][0].Span.Onset.Value - struck[from + count - 1][0].Span.Onset.Value < step)
            {
                // The hand goes on sooner: the last note has no room to come later.
                count--;
            }

            count = struck.Skip(from).Take(count).TakeWhile(notes => notes.All(note => note.Span.Duration <= step)).Count() / 2 * 2;
            if (count >= EvenNotes)
            {
                even.AddRange(struck.Skip(from).Take(count).SelectMany(static notes => notes));
            }

            from += count >= EvenNotes ? count : 1;
        }

        return [.. even];
    }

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
        int by = (12 * recipe.Octave) + recipe.Semitones;
        return by != 0 && music.Notes.Any(note => note.Pitch.MidiNumber + by is < OperationRules.LowestPitch or > OperationRules.HighestPitch)
            ? throw new InvalidOperationException(words.T("A note would leave the piano's keyboard.", "Нота вышла бы за клавиатуру фортепиано."))
            : music with
            {
                Notes = [.. Transposition.Moved(music.Notes, by)],
                Keys = [.. music.Keys.Select(key => key with { Fifths = Transposition.Moved(key.Fifths, recipe.Semitones) })],
            };
    }

    private static VariationContext Context(SourceMusic music, Words words) =>
        new(new TickSpan(Tick.Zero, Math.Max(1, music.End.Value)), new HashSet<KeepProperty>(), Key: KeyOf(music), Meter: music.Meter, Words: words);

    /// <summary>The key at the start, as its source states it, else the one its notes fit; null without notes.</summary>
    internal static MusicalKey? KeyOf(SourceMusic music) =>
        KeySignature.InForce(music.Keys, Tick.Zero) is { } key ? DraftBridges.KeyOf(key) : MusicalKey.OfHeard(music.Notes);

    private static InvalidOperationException Refused(string change, string why, Words words) =>
        new(words.T($"“{change}” does not suit this place: {why}.", $"Для этого места «{change}» не подходит: {why}."));
}