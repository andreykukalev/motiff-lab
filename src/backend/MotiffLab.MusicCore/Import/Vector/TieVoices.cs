namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// What the notes and voices of a staff tell of a tie: which chords it joins, and whether it runs over a note that ends the
/// one it starts from, and so is a slur.
/// </summary>
internal sealed class TieVoices(IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars, IReadOnlyList<VectorMeter> meters, double space)
{
    /// <summary>
    /// Whether a tie would run over a note that ends the one it starts from, so the curve is a slur: the same note struck
    /// again, or a further note of its voice. Over a note of the other voice, its stem the other way, any note may be held.
    /// A head two voices share is held where either holds it.
    /// </summary>
    /// <param name="tie">The tie.</param>
    /// <param name="overHead">Whether its curve starts over the head, as a slur does.</param>
    /// <param name="drawn">The ties the staff's curves may draw.</param>
    public bool OverNotes(Tie tie, bool overHead, List<Tie> drawn)
    {
        // The other note of a second stands a notehead's width aside, before the one tied to or after the one tied from.
        double beside = 1.3 * tie.Width;
        double after = tie.From is { } from ? from.X + beside : double.MinValue, before = tie.To is { } to ? to.X - beside : double.MaxValue;
        bool Between(double x) => x > after && x < before;
        List<VectorEvent> again = [.. events.Where(item => item.Heads.Exists(head => Between(head.X) && Math.Abs(head.Y - tie.Y) < 0.2 * tie.Width))];
        List<VectorEvent> held = HeldWith(tie, drawn);
        List<VectorEvent> further = [.. events.Where(item => !item.Grace && !item.Rest && Between(item.X) && !Holds(item, tie.To) && !held.Contains(item))];
        return events.Where(item => Holds(item, tie.From)).Cast<VectorEvent?>().DefaultIfEmpty().All(start =>
        {
            List<VectorEvent> ending = IsOfArpeggio(start, held) ? [] : further;
            return (ending.Count > 0 && IsOneVoice(tie))
                || (overHead ? again.Concat(ending) : again).Any(item => MayShareVoice(item, StemsOf(start))) || ending.Exists(item => IsOnBeamOf(item, start));
        });
    }

    /// <summary>Whether a note is one of an arpeggio's, another on its beam being held too: it sounds on under those after it.</summary>
    private static bool IsOfArpeggio(VectorEvent? note, List<VectorEvent> held) => held.Exists(item => IsOnBeamOf(item, note));

    private static bool IsOnBeamOf(VectorEvent item, VectorEvent? note) => note is { Beam: >= 0 } && item.Beam == note.Beam;

    /// <summary>The other notes tied into the chord a tie ends on.</summary>
    private List<VectorEvent> HeldWith(Tie tie, List<Tie> drawn) =>
        [.. events.Where(item => drawn.Exists(other => Holds(item, other.From) && !Holds(item, tie.From) && EndTogether(tie, other)))];

    /// <summary>Whether two ties end on one chord, or both run on past the system's end, as those of an arpeggio held into its chord do.</summary>
    private static bool EndTogether(Tie tie, Tie other) => tie.To is { } to ? other.To is { } end && Math.Abs(end.X - to.X) < 1.3 * tie.Width : other.To is null;

    /// <summary>Whether two ties start from the notes of one chord and end on those of another.</summary>
    public bool JoinSameChords(Tie tie, Tie other) =>
        events.Any(item => Holds(item, tie.From) && Holds(item, other.From)) && events.Any(item => Holds(item, tie.To) && Holds(item, other.To));

    /// <summary>Whether a tie runs from a chord to a chord, not from or to a single note.</summary>
    public bool JoinsChords(Tie tie) =>
        events.FirstOrDefault(item => Holds(item, tie.From)) is { Heads.Count: > 1 } && events.FirstOrDefault(item => Holds(item, tie.To)) is { Heads.Count: > 1 };

    private static bool Holds(VectorEvent item, PlacedGlyph? head) => head is { } one && item.Heads.Contains(one);

    /// <summary>Which way a note's voice has its stems: a whole note has none, but one that starts with it shows the other voice's.</summary>
    private bool? StemsOf(VectorEvent? note) => note is null ? null : note.StemUp
        ?? !events.FirstOrDefault(item => !item.Grace && item.StemUp is not null && Math.Abs(item.Anchor - note.Anchor) < 1.2 * space)?.StemUp;

    /// <summary>Whether a note may be of the voice with these stems: its own goes the same way, or one has none to tell by.</summary>
    private static bool MayShareVoice(VectorEvent item, bool? up) => item.Grace || item.StemUp is null || up is null || item.StemUp == up;

    /// <summary>
    /// Whether the staff has one voice in the bars a tie runs through: nowhere do two of its notes or rests start together,
    /// but for the stemless heads of one chord, and one after another they last no longer than the bar. A note of one voice
    /// ends where its next one starts.
    /// </summary>
    private bool IsOneVoice(Tie tie)
    {
        double start = tie.From is { } from ? bars.LastOrDefault(bar => bar <= from.X) : 0, end = tie.To is { } to ? bars.FirstOrDefault(bar => bar > to.X, double.MaxValue) : double.MaxValue;
        return BarTiming.Columns([.. events.Where(item => item.X >= start && item.X < end)], space)
            .TrueForAll(column => column.Count == 1 || column.TrueForAll(item => !item.Rest && item.StemUp is null))
            && Enumerable.Range(0, meters.Count).Where(bar => bars[bar] >= start && bars[bar] < end).All(bar => LeastIn(bar) <= meters[bar].Ticks);
    }

    /// <summary>The least time a bar's notes and rests take one after another, in ticks: beamed groups that may be triplets
    /// with no number count as such, and a run in half the time its number usually takes.</summary>
    private int LeastIn(int bar)
    {
        List<VectorEvent> inside = [.. events.Where(item => !item.Grace && !item.WholeBar && item.X >= bars[bar] && item.X < bars[bar + 1])];
        HashSet<VectorEvent> triplets = meters[bar].IsCompound ? [] : [.. Tuplets.Unmarked(inside)];
        return inside.Sum(item =>
        {
            (int actual, int normal) = triplets.Contains(item) ? (3, 2) : item.Tuplet;
            return ((2 * item.Written) - (item.Written >> item.Dots)) * normal / (actual >= 5 ? 2 * actual : actual);
        });
    }
}