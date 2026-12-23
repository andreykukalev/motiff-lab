namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A tie between two noteheads at one height; null for the one past the system's end or before its start.</summary>
internal sealed record Tie(PlacedGlyph? From, PlacedGlyph? To)
{
    public double Y => (From ?? To)!.Y;
}

/// <summary>The ties of one staff of a system: which notehead each tie ends on came from, and the ties that cross a system break.</summary>
internal sealed class TieMap
{
    /// <summary>The notehead each tie ending in the system starts from.</summary>
    public Dictionary<PlacedGlyph, PlacedGlyph> Back { get; } = [];

    /// <summary>Noteheads whose tie runs on past the system's end.</summary>
    public HashSet<PlacedGlyph> ToNext { get; } = [];

    /// <summary>Noteheads a tie from the system before ends on.</summary>
    public HashSet<PlacedGlyph> FromBefore { get; } = [];

    /// <summary>Where a tie starts that may as well be a slur between two notes of one pitch.</summary>
    public List<double> Unsure { get; } = [];

    public void Add(Tie tie)
    {
        if (tie is { From: { } from, To: { } to })
        {
            Back.TryAdd(to, from);
        }
        else if (tie.From is { } on)
        {
            ToNext.Add(on);
        }
        else if (tie.To is { } over)
        {
            FromBefore.Add(over);
        }
    }

    public bool Starts(PlacedGlyph head) => ToNext.Contains(head) || Back.ContainsValue(head);

    public bool Stops(PlacedGlyph head) => FromBefore.Contains(head) || Back.ContainsKey(head);
}

/// <summary>
/// Finds ties: a curve from just after one notehead, or after its dots, to just before the next at the same height. A tied
/// note keeps the accidental of the note it is tied from, across the bar line, and the two sound as one. A chord's ties are
/// read together, each on a note of its own, from the top one down.
/// </summary>
internal static class Ties
{
    public static TieMap Find(IReadOnlyList<Curve> curves, VectorStaff staff, List<PlacedGlyph> heads, IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars)
    {
        double space = staff.Space;
        // A tie from a dotted note starts after its dots, as Sibelius prints it: further from the head than from an undotted one.
        Dictionary<PlacedGlyph, double> dotted = events.Where(item => item.DotsRight is not null)
            .SelectMany(item => item.Heads.Select(head => (Head: head, After: item.DotsRight!.Value)))
            .DistinctBy(pair => pair.Head).ToDictionary(pair => pair.Head, pair => pair.After);

        if (heads.Count == 0)
        {
            return new TieMap();
        }

        List<(Curve Curve, List<Tie> Ties)> read = [.. curves.Where(curve => curve.Right - curve.Left > 0.4 * space && curve.Bottom - curve.Top < 2 * space
            && curve.Bottom > staff.Top - (6 * space) && curve.Top < staff.Bottom + (6 * space))
            .Select(curve => (curve, Between(curve, heads, head => dotted.GetValueOrDefault(head, head.Right), space, bars[^1])))];
        var together = new List<(List<Curve> Curves, List<Tie> Ties)>();
        foreach ((Curve curve, List<Tie> ties) in read)
        {
            List<Tie> drawn = [.. ties.Where(tie => !OverNotes(tie, StartsOverHead(curve, tie, space),
                item => IsHeldInto(item, tie, read.SelectMany(other => other.Ties)), events, bars, space))];
            int chord = together.FindIndex(group => group.Ties.Any(drawn.Contains));
            if (chord >= 0 && together[chord].Curves.Exists(other => curve.IsSame(other, 0.1 * space)))
            {
                continue;
            }

            if (chord >= 0)
            {
                together[chord].Curves.Add(curve);
                together[chord].Ties.AddRange(drawn.Except(together[chord].Ties).ToList());
            }
            else if (drawn.Count > 0)
            {
                together.Add(([curve], drawn));
            }
        }

        var map = new TieMap();
        foreach ((List<Curve> chord, List<Tie> ties) in together.Where(group => !IsSlur(group.Curves, group.Ties, events, space)))
        {
            foreach (Tie tie in Match([.. chord.OrderBy(curve => curve.Ends)], [.. ties.OrderBy(tie => tie.Y)]))
            {
                map.Add(tie);
                if (chord.Count == 1 && MayBeSlur(chord[0], tie, space))
                {
                    map.Unsure.Add(tie.From!.X);
                }
            }
        }

        return map;
    }

    /// <summary>The ties a curve may draw: between two noteheads, or from one past the system's end, or to one from before its start.</summary>
    /// <param name="after">Where a tie from a notehead may start: its right edge, or its dots' for a dotted note.</param>
    private static List<Tie> Between(Curve curve, List<PlacedGlyph> heads, Func<PlacedGlyph, double> after, double space, double systemEnd)
    {
        bool Beside(PlacedGlyph head) => Math.Abs(head.Y - curve.Ends) < 1.6 * space;
        List<PlacedGlyph> starts = [.. heads.Where(head => Beside(head) && curve.Left > head.X - (0.2 * space) && curve.Left < after(head) + space)];
        List<PlacedGlyph> ends = [.. heads.Where(head => Beside(head) && curve.Right > head.X - space && curve.Right < head.Right + (0.2 * space))];
        if (starts.Count > 0 && ends.Count > 0)
        {
            return [.. starts.SelectMany(from => ends.Where(to => to.X > from.Right - (0.2 * space) && Math.Abs(to.Y - from.Y) < 0.2 * space).Select(to => new Tie(from, to)))];
        }

        return curve.Right > systemEnd - (1.5 * space) ? [.. starts.Select(from => new Tie(from, null))]
            : curve.Left < heads.Min(head => head.X) ? [.. ends.Select(to => new Tie(null, to))]
            : [];
    }

    /// <summary>
    /// Whether a tie would run over a note that ends the one it starts from, so the curve is a slur: the same note struck
    /// again, or a further note of its voice. Over a note of the other voice, its stem the other way, any note may be held.
    /// </summary>
    /// <param name="heldWith">Whether a note is held into the same chord as the tie, and so ends nothing.</param>
    private static bool OverNotes(Tie tie, bool overHead, Func<VectorEvent, bool> heldWith, IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars, double space)
    {
        if (tie is not { From: { } from, To: { } to })
        {
            return false;
        }

        // The other note of a second stands a notehead's width aside, before the one tied to or after the one tied from.
        double beside = 1.1 * (from.Right - from.X);
        bool Between(double x) => x > from.X + beside && x < to.X - beside;
        VectorEvent? start = events.FirstOrDefault(item => item.Heads.Contains(from));
        List<VectorEvent> between = [.. events.Where(item => !item.Grace && !item.Rest && !item.Heads.Contains(to) && Between(item.X) && !heldWith(item))];
        return events.Any(item => MayShareVoice(item, start) && item.Heads.Any(head => Math.Abs(head.Y - from.Y) < 0.2 * (from.Right - from.X) && Between(head.X)))
            || (between.Count > 0 && ((overHead && between.Exists(item => MayShareVoice(item, start)))
                || (IsEnded(start, between, bars.Any(bar => bar > from.Right && bar < to.X)) ?? IsOneVoice(from, to, events, bars, space))));
    }

    /// <summary>
    /// Whether a note is tied into the chord a tie ends on, as the notes of an arpeggio held into its chord are, each by a
    /// curve of its own.
    /// </summary>
    private static bool IsHeldInto(VectorEvent item, Tie tie, IEnumerable<Tie> drawn) =>
        tie.To is { } to && drawn.Any(other => other.From is { } from && from != tie.From && item.Heads.Contains(from)
            && other.To is { } end && Math.Abs(end.X - to.X) < 1.1 * (to.Right - to.X));

    /// <summary>Whether a note may be of the voice of the one a tie starts from: its stem goes the same way, or one has none to tell by.</summary>
    private static bool MayShareVoice(VectorEvent item, VectorEvent? start) =>
        item.Grace || item.StemUp is null || start?.StemUp is null || item.StemUp == start.StemUp;

    /// <summary>
    /// Whether the notes after a beamed one end it: in one bar a further note of its beam does; over the bar line it may be
    /// held under them. Null when its beam does not tell.
    /// </summary>
    private static bool? IsEnded(VectorEvent? start, List<VectorEvent> between, bool overBarLine) =>
        start is not { Beam: >= 0 } ? null : overBarLine ? false : between.Exists(item => item.Beam == start.Beam) ? true : null;

    /// <summary>
    /// Whether the staff has one voice in the bars from one note to another: nowhere do two of its notes or rests start
    /// together, but for the stemless heads of one chord. A note of one voice ends where its next one starts.
    /// </summary>
    private static bool IsOneVoice(PlacedGlyph from, PlacedGlyph to, IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars, double space)
    {
        double start = bars.LastOrDefault(bar => bar <= from.X), end = bars.FirstOrDefault(bar => bar > to.X, double.MaxValue);
        return BarTiming.Columns([.. events.Where(item => item.X >= start && item.X < end)], space)
            .TrueForAll(column => column.Count == 1 || column.TrueForAll(item => item.StemUp is null));
    }

    /// <summary>
    /// Whether the only curve over two chords is a slur: it starts over the middle of the head, or past it and bows higher than
    /// a tie does. LilyPond starts a chord's outer tie past the middle too, but bows no tie more than three quarters of a space.
    /// </summary>
    private static bool IsSlur(List<Curve> curves, List<Tie> ties, IReadOnlyList<VectorEvent> events, double space) =>
        curves.Count == 1 && ties.All(tie => tie is { From: { } from, To: { } to }
            && (StartsOverHead(curves[0], tie, space) || (curves[0].Rise > 0.75 * space && curves[0].Left < from.Right - (0.25 * space)))
            && events.FirstOrDefault(item => item.Heads.Contains(from)) is { Heads.Count: > 1 } && events.FirstOrDefault(item => item.Heads.Contains(to)) is { Heads.Count: > 1 });

    /// <summary>Whether the curve starts over the middle of the head the tie would, as a slur does.</summary>
    private static bool StartsOverHead(Curve curve, Tie tie, double space) => tie.From is { } from && curve.Left < ((from.X + from.Right) / 2) + (0.1 * space);

    /// <summary>
    /// Whether the one curve between two notes of one pitch runs exactly from the middle of the first head to the middle of
    /// the next, as LilyPond draws a slur: read as a tie, it is a guess. Sibelius draws both a little past the middle, where
    /// nothing tells them apart, and its ties are far more: those are read as ties.
    /// </summary>
    private static bool MayBeSlur(Curve curve, Tie tie, double space)
    {
        bool AtMiddle(PlacedGlyph head, double x) => Math.Abs(x - ((head.X + head.Right) / 2)) < 0.05 * space;
        return tie is { From: { } from, To: { } to } && AtMiddle(from, curve.Left) && AtMiddle(to, curve.Right);
    }

    /// <summary>The tie each curve draws, both in order from the top, so that the curves stand as near their notes as they can.</summary>
    private static List<Tie> Match(IReadOnlyList<Curve> curves, IReadOnlyList<Tie> ties)
    {
        const double Unread = 1000;
        // best[c, t]: how the curves from c on draw the ties from t on, and how far from them they stand.
        var best = new (double Far, List<Tie> Ties)[curves.Count + 1, ties.Count + 1];
        for (int c = curves.Count; c >= 0; c--)
        {
            for (int t = ties.Count; t >= 0; t--)
            {
                if (c == curves.Count || t == ties.Count)
                {
                    best[c, t] = (Unread * (curves.Count - c), []);
                    continue;
                }

                (double far, List<Tie> rest) = best[c + 1, t + 1];
                (double Far, List<Tie> Ties)[] ways = [(far + Math.Abs(curves[c].Ends - ties[t].Y), [ties[t], .. rest]), best[c, t + 1], (best[c + 1, t].Far + Unread, best[c + 1, t].Ties)];
                best[c, t] = ways.MinBy(way => way.Far);
            }
        }

        return best[0, 0].Ties;
    }
}