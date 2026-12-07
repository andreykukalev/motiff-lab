namespace MotiffLab.MusicCore.Analysis;

/// <summary>A measure of the map that marks the piece's peak (<see cref="DnaPeak"/>).</summary>
public enum PeakMeasure
{
    /// <summary>The highest notes: the register lane's top.</summary>
    Highest,

    /// <summary>The most notes a beat: the density lane's top.</summary>
    Busiest,

    /// <summary>The loudest notes: the dynamics lane's top, only where the notes are played louder and softer.</summary>
    Loudest,
}

/// <summary>
/// The place the piece builds to (v1.15, «Где вершина»): the bars where at least two of the map's measures reach their
/// top together, with the measures that do, and the line that says so.
/// </summary>
/// <param name="Why">The measures at their top here, in the order highest, busiest, loudest.</param>
public sealed record DnaPeak(int FirstBar, int LastBar, IReadOnlyList<PeakMeasure> Why)
{
    /// <summary>"The peak: the highest notes and the busiest stretch of the piece meet here, bars 41–44.": the role first, as the map's mark.</summary>
    public string Text { get; init; } = "";

    public bool Equals(DnaPeak? other) =>
        other is not null && FirstBar == other.FirstBar && LastBar == other.LastBar && Text == other.Text && Why.SequenceEqual(other.Why);

    public override int GetHashCode() => HashCode.Combine(FirstBar, LastBar, Why.Count);
}

/// <summary>
/// Piece DNA's peak (v1.15, «Знакомство»), read from the lanes the map already measures and nothing else: every stretch of
/// <see cref="PeakBars"/> bars is measured by its highest note (register), its notes a beat (density) and, where the notes
/// are played louder and softer, its mean velocity (dynamics). A stretch is at a measure's top when it lies in the top tenth
/// of that measure's range over all the stretches; a measure that is the same everywhere says nothing. The peak is the
/// stretch at the top of the most measures, at least two, then the higher by all of them together, then the earliest,
/// without its edge bars that are at the top of none of them bar by bar; a piece of <see cref="PeakBars"/> bars or fewer, or one whose measures never meet, has none, and the map says nothing.
/// </summary>
public sealed partial record PieceDna
{
    /// <summary>The bars of a stretch the peak is looked for in.</summary>
    internal const int PeakBars = 4;

    /// <summary>A stretch or a bar is at a measure's top from this share of the way from its lowest to its highest value: the top tenth.</summary>
    private const double TopShare = 0.9;

    /// <summary>Where the piece builds to; null where its measures never meet (see the class).</summary>
    public DnaPeak? Peak { get; init; }

    private static DnaPeak? PeakOf(IReadOnlyList<DnaRange> register, IReadOnlyList<DnaBarLevel> density, IReadOnlyList<DnaBarLevel> dynamics, Words w)
    {
        if (density.Count <= PeakBars)
        {
            return null;
        }

        int[] starts = [.. density.Take(density.Count - PeakBars + 1).Select(static level => level.Bar)];
        (PeakMeasure Measure, Dictionary<int, double> Bars, Func<IEnumerable<double>, double> Fold)[] lanes =
        [
            (PeakMeasure.Highest, register.ToDictionary(static range => range.Bar, static range => (double)range.High), static values => values.Max()),
            (PeakMeasure.Busiest, density.ToDictionary(static level => level.Bar, static level => level.Value), static values => values.Average()),
            (PeakMeasure.Loudest, dynamics.ToDictionary(static level => level.Bar, static level => level.Value), static values => values.Average()),
        ];
        (PeakMeasure Measure, double?[] Values)[] measures = [.. lanes.Select(lane => (lane.Measure, starts.Select(start => Over(lane.Bars, start, lane.Fold)).ToArray()))];

        // Each stretch: the measures at their top there, and how high it is by all of them, each from 0 to 1.
        var tops = new List<PeakMeasure>[starts.Length];
        double[] heights = new double[starts.Length];
        for (int i = 0; i < starts.Length; i++)
        {
            tops[i] = [];
        }

        foreach ((PeakMeasure measure, double?[] values) in measures)
        {
            double[] known = [.. values.OfType<double>()];
            if (known.Length == 0 || known.Max() <= known.Min())
            {
                continue;
            }

            (double low, double high) = (known.Min(), known.Max());
            for (int i = 0; i < starts.Length; i++)
            {
                double share = values[i] is { } value ? (value - low) / (high - low) : 0;
                heights[i] += share;
                if (share >= TopShare)
                {
                    tops[i].Add(measure);
                }
            }
        }

        int best = Enumerable.Range(0, starts.Length)
            .OrderByDescending(i => tops[i].Count).ThenByDescending(i => heights[i]).ThenBy(i => i)
            .First();
        if (tops[best].Count < 2)
        {
            return null;
        }

        (int first, int last) = Trimmed(starts[best], [.. lanes.Where(lane => tops[best].Contains(lane.Measure)).Select(static lane => lane.Bars)]);
        string[] said = [.. tops[best].Select(measure => measure switch
        {
            PeakMeasure.Highest => w.T("the highest notes", "самые высокие ноты"),
            PeakMeasure.Busiest => w.T("the busiest stretch", "самое плотное движение"),
            _ => w.T("the loudest playing", "самая громкая игра"),
        })];
        return new DnaPeak(first, last, tops[best])
        {
            Text = w.T(
                $"The peak: {w.Joined(said)} of the piece meet here, {w.Bars(first, last)}.",
                $"Вершина: здесь сходятся {w.Joined(said)} пьесы, {w.Bars(first, last)}."),
        };
    }

    /// <summary>
    /// The stretch from <paramref name="start"/> without the bars at its edges that are at the top tenth of none of the
    /// measures that meet there, bar by bar over the whole piece (a climax of two bars is not called four); the whole
    /// stretch when no bar of it is.
    /// </summary>
    private static (int First, int Last) Trimmed(int start, Dictionary<int, double>[] measures)
    {
        bool AtTop(int bar) => measures.Any(bars => bars.TryGetValue(bar, out double value) && bars.Values.Max() > bars.Values.Min()
            && (value - bars.Values.Min()) / (bars.Values.Max() - bars.Values.Min()) >= TopShare);
        int[] marked = [.. Enumerable.Range(start, PeakBars).Where(AtTop)];
        return marked.Length == 0 ? (start, start + PeakBars - 1) : (marked[0], marked[^1]);
    }

    /// <summary>A measure over the stretch of <see cref="PeakBars"/> bars from <paramref name="start"/>, from the bars that have it; null where none has.</summary>
    private static double? Over(Dictionary<int, double> bars, int start, Func<IEnumerable<double>, double> fold)
    {
        double[] values = [.. Enumerable.Range(start, PeakBars).Where(bars.ContainsKey).Select(bar => bars[bar])];
        return values.Length == 0 ? null : fold(values);
    }
}