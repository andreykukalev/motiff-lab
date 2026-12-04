using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>Where the left hand's first finger rests from an onset on: the fret its position is named by.</summary>
internal readonly record struct HandPosition(Tick At, int Fret);

/// <summary>
/// The left hand's fingers of a guitar version (version 1.10, decision record 0038 section 9): derived from the places the
/// engine laid the notes at, with no path search of its own. At each onset the hand can be where its first finger reaches
/// every fretted note sounding (<see cref="Fretboard.HandOf"/>). Its position, the fret its first finger rests at, stays
/// while every onset allows it, and open strings alone never move it; at the first fretted note, and where it must move,
/// the first finger goes to the lowest fret the hand plays until it must move again (the highest fret every onset from
/// there in a row allows). Where it must move while notes struck earlier are still held, it moves where those were struck
/// instead, when one position from there allows every onset up to here. At each onset the frets sounding take fingers in
/// their order, a higher fret a higher finger, one fret one finger (a barre): each as near as it can to its own, a struck
/// note's the finger its fret is from the position (fret − position + 1, the fourth beyond the four frets the fingers
/// cover), a held note's the finger it has; a held note changes finger only where the order leaves no other way, and then
/// as little as it can, still in order with every note it sounded with. An open string is 0. Pure: the same notes give
/// the same fingers.
/// </summary>
/// <param name="Fingers">Each note's finger by id: 1 to 4, 0 for an open string.</param>
/// <param name="Positions">The hand's position at the first fretted note and wherever it moves, in time order.</param>
internal sealed record GuitarFingering(IReadOnlyDictionary<string, int> Fingers, IReadOnlyList<HandPosition> Positions)
{
    /// <summary>The fingers of the notes as they are laid, in the version's order.</summary>
    public static GuitarFingering Of(IReadOnlyList<FrettedNote> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        Tick[] onsets = [.. notes.Select(static note => note.Note.Span.Onset).Distinct().Order()];
        FrettedNote[][] sounding = Sounding(notes, onsets);
        int?[] positions = PositionsAt(sounding, onsets);
        var fingers = new Dictionary<string, int>(StringComparer.Ordinal);
        var bounds = new Dictionary<string, (int Floor, int Ceiling)>(StringComparer.Ordinal);
        var moves = new List<HandPosition>();
        for (int index = 0; index < onsets.Length; index++)
        {
            if (positions[index] is { } position && (moves.Count == 0 || moves[^1].Fret != position))
            {
                moves.Add(new HandPosition(onsets[index], position));
            }

            Finger(sounding[index], onsets[index], positions[index] ?? 0, fingers, bounds);
        }

        return new GuitarFingering(fingers, moves);
    }

    /// <summary>At each onset, the notes struck there and those held over it, in one pass over the notes in time order.</summary>
    private static FrettedNote[][] Sounding(IReadOnlyList<FrettedNote> notes, Tick[] onsets)
    {
        FrettedNote[] ordered = [.. notes.OrderBy(static note => note.Note.Span.Onset)];
        var held = new List<FrettedNote>();
        int next = 0;
        return [.. onsets.Select(at =>
        {
            held.RemoveAll(note => note.Note.Span.End <= at);
            while (next < ordered.Length && ordered[next].Note.Span.Onset == at)
            {
                held.Add(ordered[next++]);
            }

            return held.ToArray();
        })];
    }

    /// <summary>
    /// The hand's position at each onset, null before the first fretted note: it stays while the onset allows it; where it
    /// must move it goes to <see cref="Run"/>'s fret, from the onset the held notes were struck at (<see cref="MoveFrom"/>).
    /// </summary>
    private static int?[] PositionsAt(FrettedNote[][] sounding, Tick[] onsets)
    {
        (int Low, int High)?[] hands = [.. sounding.Select(static each => Fretboard.HandOf([.. each.Select(static note => note.Position)]))];
        int?[] positions = new int?[onsets.Length];
        int? position = null;
        for (int index = 0; index < onsets.Length; index++)
        {
            if (hands[index] is { } hand && (position is not { } at || Fretboard.Shift((at, at), hand) > 0))
            {
                int from = position is null ? index : MoveFrom(sounding, onsets, hands, index);
                position = Run(hands, from).Fret;
                Array.Fill(positions, position, from, index - from);
            }

            positions[index] = position;
        }

        return positions;
    }

    /// <summary>
    /// Where the hand moves when it must at <paramref name="index"/>: at the onset the fretted notes still held there were
    /// struck, and on back while notes are held over that one, as far as one position allows every onset up to
    /// <paramref name="index"/>.
    /// </summary>
    private static int MoveFrom(FrettedNote[][] sounding, Tick[] onsets, (int Low, int High)?[] hands, int index)
    {
        int from = index;
        while (sounding[from].Where(note => note.Position.Fret > 0 && note.Note.Span.Onset < onsets[from]).Select(static note => (Tick?)note.Note.Span.Onset).Min() is { } struck)
        {
            int back = Array.BinarySearch(onsets, struck);
            if (Run(hands, back).Last < index)
            {
                break;
            }

            from = back;
        }

        return from;
    }

    /// <summary>
    /// From <paramref name="from"/>, the onsets one position allows in a row (an onset on open strings alone allows any):
    /// the last of them, and the fret the first finger goes to, the highest they all allow.
    /// </summary>
    private static (int Last, int Fret) Run((int Low, int High)?[] hands, int from)
    {
        (int Low, int High) shared = hands[from]!.Value;
        int last = from;
        for (int index = from + 1; index < hands.Length; index++)
        {
            if (hands[index] is { } next)
            {
                (int low, int high) = (Math.Max(shared.Low, next.Low), Math.Min(shared.High, next.High));
                if (low > high)
                {
                    break;
                }

                shared = (low, high);
            }

            last = index;
        }

        return (last, shared.High);
    }

    /// <summary>
    /// The fingers at <paramref name="at"/>, with the hand at <paramref name="position"/>: an open string struck there 0; the
    /// frets sounding fingers in their order (<see cref="Ordered"/>), which the notes struck take and a held note keeps or,
    /// where the order leaves no other way, changes to. Each fretted note's <paramref name="bounds"/> narrow to stay in order
    /// with the frets it sounds with.
    /// </summary>
    private static void Finger(FrettedNote[] sounding, Tick at, int position, Dictionary<string, int> fingers, Dictionary<string, (int Floor, int Ceiling)> bounds)
    {
        foreach (FrettedNote open in sounding.Where(note => note.Note.Span.Onset == at && note.Position.Fret == 0))
        {
            fingers[open.Note.Id] = 0;
        }

        FrettedNote[][] frets = [.. sounding.Where(static note => note.Position.Fret > 0).GroupBy(static note => note.Position.Fret).OrderBy(static group => group.Key).Select(static group => group.ToArray())];
        if (frets.Length == 0)
        {
            return;
        }

        (int Finger, bool Held, int Floor, int Ceiling)[] wishes = [.. frets.Select(notes => notes.FirstOrDefault(note => note.Note.Span.Onset < at) is { } held
            ? (fingers[held.Note.Id], true, bounds[held.Note.Id].Floor, bounds[held.Note.Id].Ceiling)
            : (Math.Clamp(notes[0].Position.Fret - position + 1, 1, Fretboard.MaxFingers), false, 1, Fretboard.MaxFingers))];
        int[] chosen = Ordered(wishes);
        for (int group = 0; group < frets.Length; group++)
        {
            int floor = group > 0 ? chosen[group - 1] + 1 : 1;
            int ceiling = group + 1 < frets.Length ? chosen[group + 1] - 1 : Fretboard.MaxFingers;
            foreach (FrettedNote note in frets[group])
            {
                fingers[note.Note.Id] = chosen[group];
                (int Floor, int Ceiling) was = bounds.GetValueOrDefault(note.Note.Id, (1, Fretboard.MaxFingers));
                bounds[note.Note.Id] = (Math.Max(was.Floor, floor), Math.Min(was.Ceiling, ceiling));
            }
        }
    }

    /// <summary>
    /// The fingers of frets in their order, rising (at most four frets: four fingers): of every rising choice, the one that
    /// leaves the fewest held notes out of their bounds, then changes the fewest held notes' fingers and by the least, then
    /// moves the struck ones least from their own; the first such in order. More frets than fingers (never laid) keep
    /// their own.
    /// </summary>
    private static int[] Ordered((int Finger, bool Held, int Floor, int Ceiling)[] wishes) =>
        Rising(wishes.Length, 1).MinBy(choice =>
        {
            (int Out, int Changed, int Held, int Struck) cost = default;
            for (int group = 0; group < choice.Length; group++)
            {
                (int finger, bool held, int floor, int ceiling) = wishes[group];
                int moved = Math.Abs(choice[group] - finger);
                cost = held
                    ? (cost.Out + (choice[group] < floor || choice[group] > ceiling ? 1 : 0), cost.Changed + (moved > 0 ? 1 : 0), cost.Held + moved, cost.Struck)
                    : cost with { Struck = cost.Struck + moved };
            }

            return cost;
        }) ?? [.. wishes.Select(static wish => wish.Finger)];

    /// <summary>Every rising choice of <paramref name="count"/> fingers from <paramref name="lowest"/> to the fourth, in order.</summary>
    private static IEnumerable<int[]> Rising(int count, int lowest) =>
        count == 0
            ? [[]]
            : Enumerable.Range(lowest, Math.Max(0, Fretboard.MaxFingers - lowest - count + 2)).SelectMany(first => Rising(count - 1, first + 1).Select(rest => (int[])[first, .. rest]));
}