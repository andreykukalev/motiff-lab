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

        var together = new List<(List<Curve> Curves, List<Tie> Ties)>();
        foreach (Curve curve in curves.Where(curve => curve.Right - curve.Left > 0.8 * space && curve.Bottom - curve.Top < 2 * space
            && curve.Bottom > staff.Top - (6 * space) && curve.Top < staff.Bottom + (6 * space)))
        {
            List<Tie> drawn = Between(curve, heads, head => dotted.GetValueOrDefault(head, head.Right), space, bars[^1]);
            drawn.RemoveAll(tie => OverNotes(tie, events, bars));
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
    /// again, or in one bar a note further along its beam. Over the bar line a beamed note may be held under the next ones,
    /// and over a note of the other voice, its stem the other way, any note may.
    /// </summary>
    private static bool OverNotes(Tie tie, IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars)
    {
        if (tie is not { From: { } from, To: { } to })
        {
            return false;
        }

        bool Between(double x) => x > from.Right && x < to.X;
        VectorEvent? start = events.FirstOrDefault(item => item.Heads.Contains(from));
        bool OwnVoice(VectorEvent item) => item.Grace || item.StemUp is null || start?.StemUp is null || item.StemUp == start.StemUp;
        return events.Any(item => OwnVoice(item) && item.Heads.Any(head => Math.Abs(head.Y - from.Y) < 0.2 * (from.Right - from.X) && Between(head.X)))
            || (start is { Beam: >= 0 } && !bars.Any(Between) && events.Any(item => item.Beam == start.Beam && !item.Grace && Between(item.X)));
    }

    /// <summary>
    /// Whether the only curve over two chords is a slur: it starts over the head, and bows higher than a tie does. LilyPond
    /// starts a chord's outer tie over the head too, but bows no tie more than three quarters of a space.
    /// </summary>
    private static bool IsSlur(List<Curve> curves, List<Tie> ties, IReadOnlyList<VectorEvent> events, double space) =>
        curves.Count == 1 && curves[0].Rise > 0.75 * space && ties.All(tie => tie is { From: { } from, To: { } to } && curves[0].Left < from.Right - (0.25 * space)
            && events.FirstOrDefault(item => item.Heads.Contains(from)) is { Heads.Count: > 1 } && events.FirstOrDefault(item => item.Heads.Contains(to)) is { Heads.Count: > 1 });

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