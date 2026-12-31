using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;
using MotiffLab.MusicCore.Variations;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>The rhythms of a try that change pairs of notes: «Пунктир», «Свинг» and, back from both, «Ровно».</summary>
internal static class TryPairs
{
    /// <summary>The fewest even notes in a row that take a dotted or swung rhythm: two pairs.</summary>
    private const int EvenNotes = 4;

    /// <summary>The share of <see cref="RhythmReshape.InPairs"/> that makes a pair swung, softer than dotted: 2:1.</summary>
    private const int SwungShare = 3;

    private const long Quarter = CanonicalTime.TicksPerQuarter;

    /// <summary>The distance of two even notes in a row, the widest first.</summary>
    private static readonly long[] s_steps = [Quarter, Quarter / 2, Quarter / 4];

    /// <exception cref="InvalidOperationException">There are no such pairs, its message the musician's.</exception>
    public static IReadOnlyList<Note> Of(SourceMusic music, TryRhythm rhythm, Words words)
    {
        Dictionary<string, Hand> hands = StaffHands.Of(music.Notes);
        ILookup<Hand, Note> played = music.Notes.ToLookup(note => hands[note.Id]);
        return rhythm switch
        {
            TryRhythm.Dotted => LongShort(music, played, s_steps, RhythmReshape.DottedShare, rhythm, words),
            TryRhythm.Swing => LongShort(music, played, s_steps[1..], SwungShare, rhythm, words),
            TryRhythm.Straight => Straight(music, played, words),
            _ => throw new ArgumentOutOfRangeException(nameof(rhythm), rhythm, "Not a rhythm of pairs."),
        };
    }

    /// <summary>
    /// The even notes of one hand in pairs, long and short, the right hand's, or the left's where the right has none: only a
    /// run of at least two pairs in one bar, so a bar where the hands share one figure stays as written (B-46: in Für Elise
    /// bars 1 and 5 change, the others do not). What the other hand strikes with a note that moves goes along with it.
    /// </summary>
    private static Note[] LongShort(SourceMusic music, ILookup<Hand, Note> played, long[] steps, int share, TryRhythm rhythm, Words words)
    {
        MeterMap meter = music.Meter;
        (Hand hand, Hand other) = (Hand.Right, Hand.Left);
        List<Run> runs = Even(played[hand], meter, steps);
        if (runs.Count == 0)
        {
            (hand, other) = (other, hand);
            runs = Even(played[hand], meter, steps);
        }

        if (runs.Count == 0)
        {
            throw TryMusic.Refused(TryLabels.Rhythm(rhythm, words), words.T("no hand has four even notes in a row", "ни у одной руки нет четырёх ровных нот подряд"), words);
        }

        Note[] paired = [.. runs.SelectMany(static run => run.Struck).SelectMany(static notes => notes), .. Along(runs, Struck(played[other]))];
        return [.. music.Notes.Except(paired), .. RhythmReshape.InPairs(paired, meter, share)];
    }

    /// <summary>The notes the other hand strikes together with the second of a pair, and with its first before that, where it plays nothing between.</summary>
    private static IEnumerable<Note> Along(List<Run> runs, Note[][] struck)
    {
        Dictionary<Tick, int> at = struck.Index().ToDictionary(static each => each.Item[0].Span.Onset, static each => each.Index);
        foreach (Run run in runs)
        {
            for (int second = 1; second < run.Struck.Length; second += 2)
            {
                Tick onset = run.Struck[second][0].Span.Onset;
                if (!at.TryGetValue(onset, out int index)
                    || (index > 0 && onset.Value - struck[index - 1][0].Span.Onset.Value < run.Step)
                    || (index + 1 < struck.Length && struck[index + 1][0].Span.Onset.Value - onset.Value < run.Step)
                    || struck[index].Any(note => note.Span.Duration > run.Step))
                {
                    continue;
                }

                foreach (Note note in at.TryGetValue(onset.Offset(-run.Step), out int before) ? [.. struck[before], .. struck[index]] : struck[index])
                {
                    yield return note;
                }
            }
        }
    }

    /// <summary>The runs of even notes of a hand a step apart, each in one bar, from a pair's place in it, of whole pairs.</summary>
    private static List<Run> Even(IEnumerable<Note> hand, MeterMap meter, long[] steps)
    {
        Note[][] struck = Struck(hand);
        List<Run> even = [];
        for (int from = 0; from + 1 < struck.Length;)
        {
            Tick onset = struck[from][0].Span.Onset;
            long step = struck[from + 1][0].Span.Onset.Value - onset.Value;
            Bar bar = meter.BarAt(onset);
            bool starts = steps.Contains(step) && (onset.Value - bar.Origin) % (2 * step) == 0;
            int count = starts ? 1 + struck.Skip(from + 1).TakeWhile((notes, index) => notes[0].Span.Onset < bar.Span.End && notes[0].Span.Onset.Value == onset.Value + ((index + 1) * step)).Count() : 0;
            if (count > 0 && from + count < struck.Length && struck[from + count][0].Span.Onset.Value - struck[from + count - 1][0].Span.Onset.Value < step)
            {
                // The hand goes on sooner: the last note has no room to come later.
                count--;
            }

            count = struck.Skip(from).Take(count).TakeWhile(notes => notes.All(note => note.Span.Duration <= step)).Count() / 2 * 2;
            if (count >= EvenNotes)
            {
                even.Add(new Run(struck[from..(from + count)], step));
            }

            from += count >= EvenNotes ? count : 1;
        }

        return even;
    }

    /// <summary>
    /// The dotted (3:1) and swung (2:1) pairs of both hands even again: the second note comes back to the middle of the pair
    /// and sounds to where it ended, the first no longer than to there. What the other hand strikes with the second alone
    /// comes back with it.
    /// </summary>
    private static Note[] Straight(SourceMusic music, ILookup<Hand, Note> played, Words words)
    {
        Note[][][] byHand = [Struck(played[Hand.Right]), Struck(played[Hand.Left])];
        Dictionary<Tick, UnevenPair> pairs = [];
        foreach (UnevenPair pair in byHand.SelectMany(struck => UnevenPairs(struck, music.Meter)))
        {
            pairs.TryAdd(pair.Second, pair);
        }

        Dictionary<Note, Note> even = [];
        foreach (Note[][] struck in byHand)
        {
            for (int index = 0; index < struck.Length; index++)
            {
                if (!pairs.TryGetValue(struck[index][0].Span.Onset, out UnevenPair? pair)
                    || (index > 0 && struck[index - 1][0].Span.Onset > pair.First)
                    || (index + 1 < struck.Length && struck[index + 1][0].Span.Onset < pair.End))
                {
                    continue;
                }

                foreach (Note note in index == 0 || struck[index - 1][0].Span.Onset != pair.First ? [] : struck[index - 1].Where(note => note.Span.End > pair.Middle && note.Span.End <= pair.Second))
                {
                    even[note] = note with { Span = TickSpan.FromBounds(pair.First, pair.Middle), Attribution = Attribution.UserEdited };
                }

                foreach (Note note in struck[index])
                {
                    even[note] = note with { Span = TickSpan.FromBounds(pair.Middle, note.Span.End), Attribution = Attribution.UserEdited };
                }
            }
        }

        return even.Count == 0
            ? throw TryMusic.Refused(TryLabels.Rhythm(TryRhythm.Straight, words), words.T("the rhythm is even already", "ритм здесь и так ровный"), words)
            : [.. music.Notes.Select(note => even.GetValueOrDefault(note, note))];
    }

    private static IEnumerable<UnevenPair> UnevenPairs(Note[][] struck, MeterMap meter)
    {
        for (int index = 0; index + 1 < struck.Length; index++)
        {
            if (UnevenStep(struck, index, meter) is { } step)
            {
                Tick first = struck[index][0].Span.Onset;
                yield return new UnevenPair(first, struck[++index][0].Span.Onset, first.Offset(step), first.Offset(2 * step));
            }
        }
    }

    /// <summary>The step the pair at <paramref name="index"/> would be even with: long–short within two steps of one bar from a pair's place in it, the long one sounding past the middle, nothing held past its second note or struck before its end; null for no such pair.</summary>
    private static long? UnevenStep(Note[][] struck, int index, MeterMap meter)
    {
        Tick onset = struck[index][0].Span.Onset;
        long apart = struck[index + 1][0].Span.Onset.Value - onset.Value;
        Bar bar = meter.BarAt(onset);
        long inBar = onset.Value - bar.Origin;
        foreach (long step in s_steps)
        {
            if ((apart == step * 3 / 2 || apart == step * 4 / 3) && (inBar % (2 * step) == 0 || inBar % meter.SignatureAt(onset).BeatTicks == 0)
                && onset.Offset(2 * step) <= bar.Span.End
                && struck[index].All(note => note.Span.Duration <= apart) && struck[index].Any(note => note.Span.Duration > step)
                && (index + 2 == struck.Length || struck[index + 2][0].Span.Onset.Value >= onset.Value + (2 * step)))
            {
                return step;
            }
        }

        return null;
    }

    /// <summary>What a hand strikes at once, in order.</summary>
    internal static Note[][] Struck(IEnumerable<Note> hand) => [.. hand.GroupBy(static note => note.Span.Onset).OrderBy(static group => group.Key).Select(static group => group.ToArray())];

    /// <summary>Even notes in a row, <paramref name="Step"/> apart.</summary>
    private sealed record Run(Note[][] Struck, long Step);

    /// <summary>A long and a short note: where they start, where the second would even with the first, and where the pair ends.</summary>
    private sealed record UnevenPair(Tick First, Tick Second, Tick Middle, Tick End);
}
