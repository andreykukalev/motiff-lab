using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// «Украшения» taken off: the grace notes, turns and trills that sound among the notes, and only what is surely one. Single
/// notes of a hand no longer than a 32nd, one right after another, all within a tone of the longer note they run into, give
/// way to it; four and more going between two neighbour notes and into nothing are a trill of the lower one.
/// </summary>
internal static class TryOrnaments
{
    /// <summary>The longest note of an ornament: a 32nd.</summary>
    private const long Longest = CanonicalTime.TicksPerQuarter / 8;

    /// <summary>A tone, the widest an ornament goes from its note.</summary>
    private const int Neighbour = 2;

    /// <summary>The fewest notes of a trill that runs into no longer note.</summary>
    private const int Trilled = 4;

    /// <exception cref="InvalidOperationException">No ornament sounds here, its message the musician's.</exception>
    public static IReadOnlyList<Note> Without(SourceMusic music, Words words)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        HashSet<Note> gone = [];
        List<Note> held = [];
        foreach (IGrouping<Hand, Note> hand in music.Notes.GroupBy(note => hands[note.Id]))
        {
            Note[][] struck = TryPairs.Struck(hand);
            for (int from = 0; from < struck.Length;)
            {
                Note[] run = [.. struck.Skip(from).TakeWhile((notes, index) => IsShort(notes) && (index == 0 || struck[from + index - 1][0].Span.End == notes[0].Span.Onset)).Select(static notes => notes[0])];
                Note? main = from + run.Length < struck.Length && struck[from + run.Length] is [var next] ? next : null;
                if (run.Length > 0 && Plain(run, main, music) is { } plain)
                {
                    gone.UnionWith([.. run, .. plain.Id == main?.Id ? [main] : Array.Empty<Note>()]);
                    held.Add(plain);
                }

                from += Math.Max(1, run.Length);
            }
        }

        return gone.Count == 0
            ? throw TryMusic.Refused(TryLabels.WithoutOrnaments(words), words.T("no grace notes or trills sound here", "здесь не звучат ни форшлаги, ни трели"), words)
            : [.. music.Notes.Where(note => !gone.Contains(note)), .. held];
    }

    private static bool IsShort(Note[] struck) => struck is [var note] && note.Span.Duration <= Longest;

    /// <summary>The note an ornament goes round, without it; null where the run is no ornament.</summary>
    private static Note? Plain(Note[] run, Note? main, SourceMusic music)
    {
        if (main is not null && run[^1].Span.End == main.Span.Onset && main.Span.Duration >= 2 * Longest
            && run.All(note => Math.Abs(note.Pitch.MidiNumber - main.Pitch.MidiNumber) <= Neighbour))
        {
            // Struck before the beat, the ornament leaves its note where it is; on the beat, it gives the note its time.
            return Weight(main.Span.Onset, music) > Weight(run[0].Span.Onset, music) ? main
                : main with { Span = TickSpan.FromBounds(run[0].Span.Onset, main.Span.End), Attribution = Attribution.UserEdited };
        }

        int[] pitches = [.. run.Select(static note => note.Pitch.MidiNumber)];
        bool trill = run.Length >= Trilled && Math.Abs(pitches[1] - pitches[0]) is > 0 and <= Neighbour && pitches.Index().All(each => each.Item == pitches[each.Index % 2]);
        return trill ? run.MinBy(static note => note.Pitch.MidiNumber)! with { Span = TickSpan.FromBounds(run[0].Span.Onset, run[^1].Span.End), Attribution = Attribution.UserEdited } : null;
    }

    /// <summary>How strong a time in its bar is, by the longest of a quarter, an eighth and a 16th that lands on it.</summary>
    private static int Weight(Tick onset, SourceMusic music)
    {
        long inBar = onset.Value - music.Meter.BarAt(onset).Origin;
        return new[] { CanonicalTime.TicksPerQuarter, CanonicalTime.TicksPerQuarter / 2, CanonicalTime.TicksPerQuarter / 4 }.Count(step => inBar % step == 0);
    }
}
