using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The left hand's bass of a try in octaves or in single notes, each bar on its own. A clear broken chord stands on its bass
/// (<see cref="BrokenBass"/>): in octaves that note is doubled wherever it is struck, in single notes it is held in place of the
/// notes the chord is broken into (<see cref="TryRecipe.Figures"/>; a try made before build 1.39 goes without). Of anything else only the octave below a bass note comes or goes, and the rest stays as written.
/// </summary>
internal static class TryBass
{
    /// <summary>The notes with the bass in single notes: of a bass written in octaves the upper note, so its octaves add the lower one back.</summary>
    public static IReadOnlyList<Note> Single(SourceMusic music, bool figures)
    {
        BarBass[] bars = [.. Bass(music, figures)];
        HashSet<Note> gone = [.. bars.SelectMany(static bar => bar.Struck).SelectMany(static each => each.Octaves), .. bars.SelectMany(static bar => bar.Broken).SelectMany(static figure => figure.Attacks).SelectMany(static each => each.Notes)];
        Note[] kept = [.. music.Notes.Where(note => !gone.Contains(note))];
        return [.. kept, .. bars.SelectMany(static bar => bar.Broken).Select(figure => Held(figure, kept))];
    }

    /// <summary>The notes with the octave below each bass note, or above where the piano ends, unless that note sounds there already.</summary>
    public static IReadOnlyList<Note> Octaves(SourceMusic music, bool figures)
    {
        List<Note> notes = [.. music.Notes];
        foreach (Note note in Bass(music, figures).SelectMany(static bar => bar.Struck).Select(static each => each.Bass))
        {
            int pitch = note.Pitch.MidiNumber - 12 >= OperationRules.LowestPitch ? note.Pitch.MidiNumber - 12 : note.Pitch.MidiNumber + 12;
            if (!notes.Any(other => other.Pitch.MidiNumber == pitch && other.Span.Onset < note.Span.End && other.Span.End > note.Span.Onset))
            {
                notes.Add(note with { Id = $"{note.Id}~o", Pitch = new Pitch(pitch), Source = null, Attribution = Attribution.UserEdited });
            }
        }

        return notes;
    }

    /// <summary>The figure's bass held until the hand strikes again or the bar ends, and no further into a silence of both hands than the figure itself.</summary>
    private static Note Held(Broken figure, Note[] others)
    {
        Tick end = figure.Attacks[^1].Notes[0].Span.End;
        while (end < figure.Until && others.Where(note => note.Span.Onset <= end && note.Span.End > end).Select(static note => (Tick?)note.Span.End).Max() is { } on)
        {
            end = on;
        }

        Note bass = figure.Attacks[0].Bass;
        return bass with { Id = $"{bass.Id}~b", Span = TickSpan.FromBounds(bass.Span.Onset, end < figure.Until ? end : figure.Until), Source = null, Attribution = Attribution.UserEdited };
    }

    /// <summary>What the left hand strikes of the bass, bar by bar.</summary>
    private static IEnumerable<BarBass> Bass(SourceMusic music, bool readFigures)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        Note[] left = [.. music.Notes.Where(note => hands[note.Id] == Hand.Left).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber)];
        MeterMap meter = music.Meter;
        foreach (TickSpan bar in music.Bars.Select(static bar => bar.Span))
        {
            Attack[] attacks = [.. TryPairs.Struck(left.Where(note => bar.Contains(note.Span.Onset))).Select(static struck => new Attack(struck))];
            Note[] tied = [.. left.Where(note => note.Span.Onset < bar.Onset && note.Span.End > bar.Onset)];
            Attack[][] figures = readFigures ? Figures(attacks, tied, meter.BarAt(bar.Onset)) : [];
            Attack[] rest = [.. attacks.Except(figures.SelectMany(static figure => figure))];
            yield return new BarBass(
                [.. BassOf(rest, attacks, tied).Where(each => !figures.Any(figure => IsTopOf(figure, each))), .. figures.SelectMany(static figure => figure.Where(each => each.Bass.Pitch == figure[0].Bass.Pitch))],
                [.. figures.Where(static figure => figure.Length > 1).Select(figure => new Broken(figure, attacks.FirstOrDefault(each => each.Onset > figure[^1].Onset)?.Onset ?? bar.End))]);
        }
    }

    /// <summary>The clear broken chords of a bar; none where one of its fast lines is not clear, so the bar stays as written.</summary>
    private static Attack[][] Figures(Attack[] bar, Note[] tied, Bar at)
    {
        List<List<Attack>> lines = [[]];
        foreach (Attack each in bar)
        {
            bool goesOn = each.IsOneNote && !IsOver(each, bar, tied, low => low.Span.End >= each.Notes[0].Span.End);
            if (!goesOn || lines[^1] is not [.., var last] || each.Onset.Value - last.Onset.Value >= CanonicalTime.TicksPerQuarter)
            {
                lines.Add([]);
            }

            if (goesOn)
            {
                lines[^1].Add(each);
            }
        }

        List<Attack[]> figures = [];
        foreach (List<Attack> line in lines.Where(static line => line.Count >= BrokenBass.FewestNotes))
        {
            if (bar.Except(line).Any(other => IsTiedUpWith(other, line)) || BrokenBass.Figures([.. line.Select(static each => each.Bass)], at) is not { } read)
            {
                return [];
            }

            int from = 0;
            figures.AddRange(read.Select(figure => line[from..(from += figure.Count)].ToArray()));
        }

        return [.. figures];
    }

    /// <summary>Whether <paramref name="each"/> comes after a broken chord on its top note or higher, so it is no bass.</summary>
    private static bool IsTopOf(Attack[] figure, Attack each) => each.Onset > figure[^1].Onset && figure.Length > 1 && each.Lowest >= figure.Max(static note => note.Lowest);

    /// <summary>Whether <paramref name="other"/> leaves a line's own bass in doubt: a lower note before it, or a chord it goes to or comes from at its own pace.</summary>
    private static bool IsTiedUpWith(Attack other, List<Attack> line) => other.Onset < line[0].Onset
        ? other.Lowest < line[0].Lowest || line[0].Onset.Value - other.Onset.Value < CanonicalTime.TicksPerQuarter
        : other.Onset.Value - line[^1].Onset.Value < CanonicalTime.TicksPerQuarter;

    /// <summary>Whether the hand struck a lower note before <paramref name="each"/> that answers to <paramref name="which"/>.</summary>
    private static bool IsOver(Attack each, Attack[] bar, Note[] tied, Func<Note, bool> which) =>
        tied.Concat(bar.SelectMany(static other => other.Notes)).Any(low => low.Span.Onset < each.Onset && low.Pitch.MidiNumber < each.Lowest && which(low));

    /// <summary>
    /// Which of <paramref name="attacks"/> are the bar's bass: not what is struck over a lower note the hand still holds, nor its
    /// chords over a bass of their own (a waltz, a stride). Of notes that leap faster than a quarter, only the first and any as low.
    /// </summary>
    /// <param name="attacks">What the hand strikes in the bar but for its clear broken chords.</param>
    /// <param name="bar">All that it strikes in the bar.</param>
    /// <param name="tied">What it holds into the bar from before, whose bass is that of the bar.</param>
    private static IEnumerable<Attack> BassOf(Attack[] attacks, Attack[] bar, Note[] tied)
    {
        Attack[] free = [.. attacks.Where(each => !IsOver(each, bar, tied, low => low.Span.End >= each.Notes[0].Span.End))];
        Attack[] chords = [.. attacks.Where(each => !each.IsOneNote && IsOver(each, bar, tied, static _ => true))];
        if (chords.Length > 0)
        {
            return free.Where(each => each.Lowest < chords.Min(static chord => chord.Lowest));
        }

        bool leaps = free.Zip(free.Skip(1)).Any(static pair =>
            Math.Abs(pair.Second.Lowest - pair.First.Lowest) > 2 && pair.Second.Onset.Value - pair.First.Onset.Value < CanonicalTime.TicksPerQuarter);
        return leaps ? free.Where(each => each.Lowest <= (tied.Length > 0 ? tied.Min(static note => note.Pitch.MidiNumber) : attacks[0].Lowest)) : free;
    }

    /// <summary>The bass of a bar: the attacks on it, and its clear broken chords.</summary>
    private sealed record BarBass(Attack[] Struck, Broken[] Broken);

    /// <summary>A broken chord from its bass on, and where the hand strikes again or the bar ends.</summary>
    private sealed record Broken(Attack[] Attacks, Tick Until);

    /// <summary>What the hand strikes at once, lowest first.</summary>
    private sealed record Attack(Note[] Notes)
    {
        public Tick Onset => Notes[0].Span.Onset;

        public int Lowest => Notes[0].Pitch.MidiNumber;

        /// <summary>One note, alone or in octaves; anything else is a chord.</summary>
        public bool IsOneNote => Notes.All(note => (note.Pitch.MidiNumber - Lowest) % 12 == 0);

        /// <summary>Its note of the bass: of a bass in octaves the upper one.</summary>
        public Note Bass => IsOneNote ? Notes[^1] : Notes[0];

        /// <summary>The lower notes of a bass in octaves that sound as long as the upper one.</summary>
        public IEnumerable<Note> Octaves => IsOneNote ? Notes.SkipLast(1).Where(note => note.Span == Bass.Span) : [];
    }
}