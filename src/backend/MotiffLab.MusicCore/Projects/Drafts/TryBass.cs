using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The left hand's bass of a try, one note at a time or in octaves, each bar on its own: a clear broken chord
/// (<see cref="BrokenFigure"/>) becomes its root held for the bar, and everything else stays as written, a bass in octaves
/// without its lower note or a single one with it.
/// </summary>
internal static class TryBass
{
    /// <summary>The notes with the bass in single notes: of a bass written in octaves the upper note, so its octaves add the lower one back.</summary>
    public static IReadOnlyList<Note> Single(SourceMusic music)
    {
        (List<Note> notes, List<Attack> bass) = Read(music);
        HashSet<Note> lower = [.. bass.SelectMany(static each => each.Octaves)];
        return [.. notes.Where(note => !lower.Contains(note))];
    }

    /// <summary>The notes with the octave below each bass note, or above where the piano ends, unless that note sounds there already.</summary>
    public static IReadOnlyList<Note> Octaves(SourceMusic music)
    {
        (List<Note> notes, List<Attack> bass) = Read(music);
        foreach (Note note in bass.Select(static each => each.Bass))
        {
            int pitch = note.Pitch.MidiNumber - 12 >= OperationRules.LowestPitch ? note.Pitch.MidiNumber - 12 : note.Pitch.MidiNumber + 12;
            if (!notes.Any(other => other.Pitch.MidiNumber == pitch && other.Span.Onset < note.Span.End && other.Span.End > note.Span.Onset))
            {
                notes.Add(note with { Id = $"{note.Id}~o", Pitch = new Pitch(pitch), Source = null, Attribution = Attribution.UserEdited });
            }
        }

        return notes;
    }

    /// <summary>The notes with each clear figure as its root held, and what the left hand strikes of the bass.</summary>
    private static (List<Note> Notes, List<Attack> Bass) Read(SourceMusic music)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        Note[] left = [.. music.Notes.Where(note => hands[note.Id] == Hand.Left).OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber)];
        List<Note> notes = [.. music.Notes];
        List<Attack> bass = [];
        foreach (TickSpan bar in music.Bars.Select(static bar => bar.Span))
        {
            Note[] struck = [.. left.Where(note => bar.Contains(note.Span.Onset))];
            Note[] tied = [.. left.Where(note => note.Span.Onset < bar.Onset && note.Span.End > bar.Onset)];
            IReadOnlyList<Note> roots = tied.Length > 0 ? [] : BrokenFigure.Roots(struck, [.. music.Notes.Where(note => bar.Contains(note.Span.Onset) && hands[note.Id] == Hand.Right)], bar);
            if (roots.Count == 0)
            {
                bass.AddRange(BassOf([.. struck.GroupBy(static note => note.Span.Onset).Select(static group => new Attack([.. group]))], tied));
                continue;
            }

            notes.RemoveAll(struck.Contains);
            notes.AddRange(roots);
            bass.AddRange(roots.Select(static root => new Attack([root])));
        }

        return (notes, bass);
    }

    /// <summary>
    /// Which attacks of a bar that is no figure are its bass: not what is struck over a lower note the hand still holds, nor
    /// its chords over a bass of their own (a waltz, a stride). Of notes that leap faster than a quarter, only the first and
    /// any as low.
    /// </summary>
    /// <param name="bar">What the hand strikes in the bar.</param>
    /// <param name="tied">What it holds into the bar from before, whose bass is that of the bar.</param>
    private static IEnumerable<Attack> BassOf(Attack[] bar, Note[] tied)
    {
        Note[] all = [.. tied, .. bar.SelectMany(static each => each.Notes)];
        bool Over(Attack each, Func<Note, bool> which) => all.Any(low => low.Span.Onset < each.Onset && low.Pitch.MidiNumber < each.Lowest && which(low));
        Attack[] free = [.. bar.Where(each => !Over(each, low => low.Span.End >= each.Notes[0].Span.End))];
        Attack[] chords = [.. bar.Where(each => !each.IsOneNote && Over(each, static _ => true))];
        if (chords.Length > 0)
        {
            return free.Where(each => each.Lowest < chords.Min(static chord => chord.Lowest));
        }

        bool leaps = free.Zip(free.Skip(1)).Any(static pair =>
            Math.Abs(pair.Second.Lowest - pair.First.Lowest) > 2 && pair.Second.Onset.Value - pair.First.Onset.Value < CanonicalTime.TicksPerQuarter);
        return leaps ? free.Where(each => each.Lowest <= (tied.Length > 0 ? tied.Min(static note => note.Pitch.MidiNumber) : bar[0].Lowest)) : free;
    }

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