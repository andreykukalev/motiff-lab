namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A tie between two noteheads at one height; null for the one past the system's end or before its start.</summary>
internal sealed record Tie(PlacedGlyph? From, PlacedGlyph? To)
{
    public double Y => (From ?? To)!.Y;

    /// <summary>How wide its noteheads are.</summary>
    public double Width => (From ?? To)!.Right - (From ?? To)!.X;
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

    /// <summary>The curves that may as well be a tie as a slur: the tie each would be, and whether it was read as one.</summary>
    public List<(Tie Tie, bool Read)> Unsure { get; } = [];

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
    public static TieMap Find(VectorPage page, VectorStaff staff, List<PlacedGlyph> heads, IReadOnlyList<VectorEvent> events, IReadOnlyList<double> bars, IReadOnlyList<VectorMeter> meters)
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

        List<(Curve Curve, List<Tie> Ties)> read = [.. page.Curves.Where(curve => curve.Right - curve.Left > 0.4 * space && curve.Bottom - curve.Top < 2 * space
            && curve.Bottom > staff.Top - (6 * space) && curve.Top < staff.Bottom + (6 * space))
            .Select(curve => (curve, Between(curve, heads, head => dotted.GetValueOrDefault(head, head.Right), space, bars[^1])))];
        var voices = new TieVoices(events, bars, meters, space);
        var slurs = new Lazy<SlurStyle>(() => new SlurStyle(page));
        var map = new TieMap();
        foreach ((List<Curve> chord, List<Tie> ties) in Together(read, voices, space))
        {
            if (chord.Count == 1 && ties.TrueForAll(tie => voices.JoinsChords(tie) && IsSlur(chord[0], tie, dotted.ContainsKey(tie.From!), space)))
            {
                if (!ties.Exists(tie => StartsOverHead(chord[0], tie, space)))
                {
                    map.Unsure.Add((ties[0], false));
                }

                continue;
            }

            foreach (Tie tie in Match([.. chord.OrderBy(curve => curve.Ends)], [.. ties.OrderBy(tie => tie.Y)]))
            {
                map.Add(tie);
                if (chord.Count == 1 ? MayBeSlur(chord[0], tie, space) || slurs.Value.Draws(chord[0], tie) : voices.JoinsChords(tie) && chord.Select(curve => BowsHigh(curve, tie, space)).Distinct().Count() > 1)
                {
                    map.Unsure.Add((tie, true));
                }
            }
        }

        return map;
    }

    /// <summary>
    /// The curves that run from one chord to another, each with the ties it may draw; one printed twice over counts once,
    /// one that runs over notes that end what it would tie draws none.
    /// </summary>
    private static List<(List<Curve> Curves, List<Tie> Ties)> Together(List<(Curve Curve, List<Tie> Ties)> read, TieVoices voices, double space)
    {
        var together = new List<(List<Curve> Curves, List<Tie> Ties)>();
        foreach ((Curve curve, List<Tie> ties) in read)
        {
            List<Tie> drawn = [.. ties.Where(tie => !voices.OverNotes(tie, StartsOverHead(curve, tie, space), [.. read.SelectMany(other => other.Ties)]))];
            int chord = together.FindIndex(group => group.Ties.Exists(tie => drawn.Exists(other => tie == other || voices.JoinSameChords(tie, other))));
            if (chord < 0 && drawn.Count > 0)
            {
                together.Add(([curve], drawn));
            }
            else if (chord >= 0 && !together[chord].Curves.Exists(other => curve.IsSame(other, 0.1 * space)))
            {
                together[chord].Curves.Add(curve);
                together[chord].Ties.AddRange(drawn.Except(together[chord].Ties).ToList());
            }
        }

        return together;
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
    /// Whether the only curve over two chords is a slur: it starts over the middle of the head, or past it and bows higher than
    /// a tie does. LilyPond starts a chord's outer tie past the middle too, but bows no tie more than three quarters of a space.
    /// </summary>
    private static bool IsSlur(Curve curve, Tie tie, bool afterDot, double space) =>
        StartsOverHead(curve, tie, space) || BowsHigh(curve, tie, space) || (!afterDot && IsFromStem(curve, tie, space));

    /// <summary>Whether a curve starts past the head, beside its stem, and ends over the middle of the next, as a slur does: the ends of an undotted note's tie stand alike.</summary>
    private static bool IsFromStem(Curve curve, Tie tie, double space) =>
        tie is { From: { } from, To: { } to } && curve.Left > from.Right && curve.Right > ((to.X + to.Right) / 2) - (0.1 * space);

    /// <summary>Whether a curve bows higher than a tie that starts over its head does; among a chord's ties one such may be a slur.</summary>
    private static bool BowsHigh(Curve curve, Tie tie, double space) => curve.Rise > 0.75 * space && tie.From is { } from && curve.Left < from.Right - (0.25 * space);

    /// <summary>Whether the curve starts over the middle of the head the tie would, as a slur does.</summary>
    private static bool StartsOverHead(Curve curve, Tie tie, double space) => tie.From is { } from && curve.Left < ((from.X + from.Right) / 2) + (0.1 * space);

    /// <summary>
    /// Whether the one curve between two notes of one pitch runs exactly from the middle of the first head to the middle of
    /// the next, as LilyPond draws a slur: read as a tie, it is a guess. Sibelius draws both a little past the middle, a
    /// hair apart, and its ties are far more: those are read as ties, to doubt where the page draws its slurs so (<see cref="SlurStyle"/>).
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