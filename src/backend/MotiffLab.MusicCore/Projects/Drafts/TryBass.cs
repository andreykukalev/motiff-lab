using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// The left hand's bass of a try, one note at a time or in octaves: the root of each chord held under it (V12's roots), and
/// as written where the hand strikes its chords over a bass of its own (a waltz, a stride) or no chord is read.
/// </summary>
internal static class TryBass
{
    /// <summary>The notes with the bass in single notes: of a bass written in octaves the upper note, so its octaves add the lower one back.</summary>
    /// <returns>The notes, and those of them that are the bass; no bass where the left hand plays nothing.</returns>
    public static (IReadOnlyList<Note> Notes, IReadOnlyList<Note> Bass) Single(IReadOnlyList<Note> notes, VariationContext context)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        Struck[] left = [.. notes.Where(note => hands[note.Id] == Hand.Left)
            .GroupBy(static note => note.Span.Onset)
            .OrderBy(static group => group.Key)
            .Select(group => new Struck(context.Beats.BarAt(group.Key).Span, [.. group.OrderBy(static note => note.Pitch.MidiNumber)]))];
        Struck[] chords = [.. left.Where(each => !each.IsOneNote && left.Any(low => low.IsOneNote && low.Bar == each.Bar && low.Onset < each.Onset && low.Lowest < each.Lowest))];
        Struck[] bass = [.. left.Except(chords).Where(each => !left.Any(low => low.Onset < each.Onset && low.Lowest < each.Lowest && low.Notes[0].Span.End >= each.Notes[0].Span.End))];
        Note[] line = [.. bass.Select(static each => each.Line)];
        Note[] single = [.. notes.Except(bass.Where(static each => each.IsOneNote).SelectMany(static each => each.Notes.SkipLast(1)))];
        if (MotifTexture.Read(single).IsSingleLine)
        {
            return (single, line);
        }

        // A bar with its own bass and chords stays: no root is read from it, and none is held into it.
        TickSpan[] own = [.. chords.Select(static each => each.Bar).Distinct()];
        bool InOwn(Note note) => own.Any(bar => bar.Contains(note.Span.Onset));
        (IReadOnlyList<Note> old, IReadOnlyList<Note> held) = BassPattern.Roots([.. single.Where(note => !InOwn(note))], context, [.. line.Where(note => !InOwn(note))]);
        List<Note> kept = [.. line.Except(old)];
        List<Note> roots = [];
        foreach (Note root in held)
        {
            long end = own.Select(static bar => bar.Onset.Value).Where(onset => onset > root.Span.Onset.Value).Append(root.Span.End.Value).Min();
            TickSpan span = TickSpan.FromBounds(root.Span.Onset, new Tick(Math.Min(end, root.Span.End.Value)));

            // A chord is read from its second note on: the root struck before it in the bar is where it is held from.
            Note[] before = [.. kept.Where(note => note.Span.Onset < span.Onset && note.Span.Onset >= context.Beats.BarAt(span.Onset).Span.Onset && !roots.Any(earlier => earlier.Span.Onset > note.Span.Onset))];
            if (before.Length > 0 && before.All(note => (note.Pitch.MidiNumber - root.Pitch.MidiNumber) % 12 == 0))
            {
                span = TickSpan.FromBounds(before[0].Span.Onset, span.End);
                kept.RemoveAll(before.Contains);
            }

            roots.Add(root with { Span = span });
        }

        return ([.. single.Where(note => !line.Contains(note) || kept.Contains(note)), .. roots], [.. roots, .. kept]);
    }

    /// <summary>The same bass with the octave below each note, or above where the piano ends, unless that note sounds there already.</summary>
    /// <returns>As <see cref="Single"/>.</returns>
    public static (IReadOnlyList<Note> Notes, IReadOnlyList<Note> Bass) Octaves(IReadOnlyList<Note> notes, VariationContext context)
    {
        (IReadOnlyList<Note> single, IReadOnlyList<Note> bass) = Single(notes, context);
        IEnumerable<Note> doubled = bass
            .Select(static note => note with
            {
                Id = $"{note.Id}~o",
                Pitch = new Pitch(note.Pitch.MidiNumber - 12 >= OperationRules.LowestPitch ? note.Pitch.MidiNumber - 12 : note.Pitch.MidiNumber + 12),
                Source = null,
                Attribution = Attribution.UserEdited,
            })
            .Where(added => !single.Any(note => note.Pitch == added.Pitch && note.Span.Onset < added.Span.End && note.Span.End > added.Span.Onset));
        return ([.. single, .. doubled], bass);
    }

    /// <summary>What the hand strikes at once, lowest first, in the bar <paramref name="Bar"/>.</summary>
    private sealed record Struck(TickSpan Bar, Note[] Notes)
    {
        public Tick Onset => Notes[0].Span.Onset;

        public int Lowest => Notes[0].Pitch.MidiNumber;

        /// <summary>One note, alone or in octaves; anything else is a chord.</summary>
        public bool IsOneNote => Notes.All(note => (note.Pitch.MidiNumber - Lowest) % 12 == 0);

        /// <summary>Its note of the bass line.</summary>
        public Note Line => IsOneNote ? Notes[^1] : Notes[0];
    }
}