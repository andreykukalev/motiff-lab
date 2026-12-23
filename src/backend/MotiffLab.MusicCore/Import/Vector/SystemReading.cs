namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>What carries from one system to the next: each staff's clef and key, and the meter.</summary>
internal sealed class ReadingState
{
    public List<VectorClef> Clefs { get; } = [];

    public List<int> Fifths { get; } = [];

    public VectorMeter? Meter { get; set; }

    /// <summary>The bars read so far in the piece.</summary>
    public int Bars { get; set; }

    /// <summary>How long the piece's first bar is when it is a pickup, short of its meter.</summary>
    public int? Pickup { get; set; }

    /// <summary>Each staff's octave line still running at the end of the last system, in octaves (0 for none).</summary>
    public List<int> Ottavas { get; } = [];

    public int OttavaOf(int staff) => staff < Ottavas.Count ? Ottavas[staff] : 0;

    public void SetOttava(int staff, int octaves)
    {
        while (Ottavas.Count <= staff)
        {
            Ottavas.Add(0);
        }

        Ottavas[staff] = octaves;
    }

    /// <summary>Each staff's notes tied on past the last system's end: their alterations by diatonic step.</summary>
    public Dictionary<int, Dictionary<int, int>> Ties { get; } = [];

    public Dictionary<int, int> TiesOf(int staff) => Ties.TryGetValue(staff, out Dictionary<int, int>? ties) ? ties : [];

    public void SetTies(int staff, Dictionary<int, int> ties) => Ties[staff] = ties;

    public VectorClef ClefOf(int staff) => staff < Clefs.Count ? Clefs[staff] : staff == 0 ? VectorClef.Treble : VectorClef.Bass;

    public int FifthsOf(int staff) => staff < Fifths.Count ? Fifths[staff] : Fifths.Count > 0 ? Fifths[0] : 0;

    public void Set(int staff, VectorClef clef, int fifths)
    {
        while (Clefs.Count <= staff)
        {
            Clefs.Add(ClefOf(Clefs.Count));
            Fifths.Add(FifthsOf(Fifths.Count));
        }

        Clefs[staff] = clef;
        Fifths[staff] = fifths;
    }
}

/// <summary>
/// Reads one system into bars: the bar lines cut it, each staff's glyphs become notes and rests, and each note's pitch is
/// spelled with the clef in force, the key signature, and the accidentals printed before it in the bar (an accidental holds
/// to the bar line, for its step and octave).
/// </summary>
internal sealed class SystemReading(VectorPage page, VectorSystem system, ReadingState state, double normalSize, IReadOnlyList<VectorStaff> pageStaves)
{
    private readonly double _space = system.Space;

    public List<string> Issues { get; } = [];

    public List<VectorBar> Read(IReadOnlyList<List<PlacedGlyph>> glyphsByStaff)
    {
        List<double> bounds = Bounds(glyphsByStaff);
        List<VectorBar> bars = [.. Enumerable.Range(0, bounds.Count - 1)
            .Select(_ => new VectorBar { Staves = [.. system.Staves.Select(_ => new List<VectorEvent>())] })];
        List<Ottava>[] ottavas = Ottavas.Find(page, system, pageStaves, state);
        for (int staff = 0; staff < system.Staves.Count; staff++)
        {
            ReadStaff(staff, [.. glyphsByStaff[staff].OrderBy(glyph => glyph.X)], bounds, bars, ottavas[staff]);
        }

        List<VectorEvent> events = [.. bars.SelectMany(bar => bar.Staves.SelectMany(events => events))];
        LeaveOthersBeams(events);
        Tuplets.Mark(page, system, events);

        // The narrow gap between the two lines of a repeat or a double bar line is no bar.
        return [.. bars.Where((bar, index) => bar.Meter is not null || bar.Staves.Any(events => events.Count > 0)
            || bounds[index + 1] - bounds[index] > 6 * _space)];
    }

    /// <summary>
    /// Takes off a beam the notes whose stem only reaches into it from the other staff: of two notes that start together, the
    /// beam is that of the one whose stem is at its end.
    /// </summary>
    private void LeaveOthersBeams(List<VectorEvent> events)
    {
        double ToEnd(VectorEvent item) => Math.Min(Math.Abs(item.StemX!.Value - page.Quads[item.Beam].Left), Math.Abs(item.StemX!.Value - page.Quads[item.Beam].Right));
        List<VectorEvent> strangers = [.. events.Where(item => item.Beam >= 0).GroupBy(item => item.Beam).SelectMany(beam => beam.Where(item => beam.Any(other =>
            other.Staff != item.Staff && Math.Abs(other.Anchor - item.Anchor) < 0.5 * _space && ToEnd(other) < ToEnd(item) - (0.5 * _space))))];
        foreach (VectorEvent item in strangers)
        {
            (item.Beam, item.Beams) = (-1, 0);
        }
    }

    /// <summary>
    /// Where the bars start and end: the system's left edge, every bar line, and its right edge when no bar line closes it.
    /// What stands between two bar lines with no note or rest is no bar: a key set between a double bar line and a repeat's,
    /// or after the last bar line a key, a meter or a clef that warns of the next system's.
    /// </summary>
    private List<double> Bounds(IReadOnlyList<List<PlacedGlyph>> glyphsByStaff)
    {
        List<double> bounds = [system.Left, .. system.BarLines.Where(x => x > system.Left + _space)];
        if (system.Right - bounds[^1] > 4 * _space)
        {
            bounds.Add(system.Right);
        }

        for (int bar = bounds.Count - 2; bar > 0; bar--)
        {
            if (OnlySigns(glyphsByStaff, bounds[bar], bounds[bar + 1], last: bar == bounds.Count - 2))
            {
                bounds.RemoveAt(bar + 1);
            }
        }

        return bounds;
    }

    /// <summary>
    /// Whether all between two bar lines is a key, or after the last one a key, a meter or a clef, up to the next line. In a
    /// wider cell something stands that is not read, a repeated bar's sign say: that is a bar, and an empty one is doubted.
    /// </summary>
    private bool OnlySigns(IReadOnlyList<List<PlacedGlyph>> glyphsByStaff, double from, double to, bool last)
    {
        List<PlacedGlyph> inside = [.. glyphsByStaff.SelectMany(glyphs => glyphs).Where(glyph => glyph.X > from && glyph.X < to)];
        double end = inside.Where(glyph => glyph.Glyph.IsAccidental() || (last && (glyph.Glyph.IsClef() || glyph.Glyph.IsMeter())))
            .Select(glyph => glyph.Right).DefaultIfEmpty(double.MinValue).Max();
        return !inside.Any(glyph => glyph.Glyph.IsNotehead() || glyph.Glyph.IsRest()) && to - end < 5 * _space;
    }

    private void ReadStaff(int index, List<PlacedGlyph> glyphs, List<double> bounds, List<VectorBar> bars, List<Ottava> ottavas)
    {
        VectorStaff staff = system.Staves[index];
        List<PlacedGlyph> heads = [.. glyphs.Where(glyph => glyph.Glyph.IsNotehead())];
        var chords = new Chords(page, staff, index, system.BarLines, normalSize);
        List<VectorEvent> events = chords.Read(glyphs);

        List<(double X, VectorClef Clef)> clefs = [.. glyphs.Where(glyph => glyph.Glyph.IsClef()).Select(glyph => (glyph.X, VectorClef.Of(glyph.Glyph, staff, glyph.Y)))];
        VectorClef before = state.ClefOf(index);
        VectorClef ClefAt(double x) => clefs.FindLastIndex(clef => clef.X <= x) is int at and >= 0 ? clefs[at].Clef : before;

        List<PlacedGlyph> accidentals = [.. glyphs.Where(glyph => glyph.Glyph.IsAccidental())];
        var keys = new List<(int Bar, int Fifths)>();
        var used = new HashSet<PlacedGlyph>();
        for (int bar = 0; bar < bars.Count; bar++)
        {
            double start = bar == 0 ? StartOfSystem(glyphs, clefs, events) : bounds[bar];
            double firstEvent = events.Where(item => item.X >= bounds[bar]).Select(item => item.X).DefaultIfEmpty(bounds[bar + 1]).First();
            if (Signatures.Key(accidentals.Where(glyph => glyph.X < firstEvent), heads, staff, ClefAt(start), start) is { } key
                && (key.Glyphs.Count > 1 || (bar == 0 && key.Fifths == state.FifthsOf(index)) || !IsNotes(key.Glyphs[0], heads, accidentals, chords.Issues)))
            {
                keys.Add((bar, key.Fifths));
                used.UnionWith(key.Glyphs);
            }
            else if (bar == 0)
            {
                keys.Add((0, 0));
            }
        }

        Dictionary<PlacedGlyph, MusicGlyph> written = Attach(accidentals.Where(glyph => !used.Contains(glyph)), heads, staff, bounds[^1], chords.Issues);
        TieMap ties = Ties.Find(page.Curves, staff, heads, events, bounds);
        foreach ((double x, string text) in chords.Issues.Concat(ties.Unsure.Select(x => (x, $"a curve at x {x:F0} was read as a tie and may be a slur"))))
        {
            Issues.Add($"staff {index + 1}: {text}");
            bars[Math.Clamp(bounds.FindLastIndex(bound => bound <= x), 0, bars.Count - 1)].Doubtful = true;
        }

        PlaceMeters(Signatures.Meters(glyphs, staff, normalSize), bounds, bars);
        PlaceClefs(index, clefs, bounds, bars);
        int Octaves(double x) => ottavas.Where(ottava => x >= ottava.From - (0.5 * _space) && x <= ottava.To + (0.5 * _space)).Sum(ottava => ottava.Octaves);
        Spell(index, events, (bounds, bars), keys, new Spelling(staff, written, ties, (ClefAt, Octaves)) { FromBefore = state.TiesOf(index) });
        state.Set(index, clefs.Count > 0 ? clefs[^1].Clef : state.ClefOf(index), keys[^1].Fifths);
    }

    /// <summary>Where a system's key signature may start: after the clef that opens it, or at its left edge.</summary>
    private double StartOfSystem(List<PlacedGlyph> glyphs, List<(double X, VectorClef Clef)> clefs, List<VectorEvent> events)
    {
        double firstEvent = events.Count > 0 ? events[0].X : system.Right;
        PlacedGlyph? opening = glyphs.FirstOrDefault(glyph => glyph.Glyph.IsClef() && glyph.X < firstEvent);
        return opening?.Right ?? (clefs.Count > 0 && clefs[0].X < firstEvent ? clefs[0].X : system.Left);
    }

    /// <summary>
    /// The accidental written before each notehead: the nearest one to its left at its height. One over a head belongs to a
    /// trill or a turn printed there; one that fits no head at all is added to <paramref name="unplaced"/>.
    /// </summary>
    private Dictionary<PlacedGlyph, MusicGlyph> Attach(IEnumerable<PlacedGlyph> accidentals, List<PlacedGlyph> heads, VectorStaff staff, double end, List<(double X, string Text)> unplaced)
    {
        var written = new Dictionary<PlacedGlyph, MusicGlyph>();
        foreach (PlacedGlyph accidental in accidentals.OrderByDescending(glyph => glyph.X))
        {
            if (HeadOf(accidental, heads.Where(head => !written.ContainsKey(head))) is { } head)
            {
                written[head] = accidental.Glyph;
            }
            else if (accidental.X < end && !heads.Any(head => accidental.X < head.Right && accidental.Right > head.X))
            {
                unplaced.Add((accidental.X, $"an accidental at x {accidental.X:F0} is before no notehead"));
            }
        }

        return written;
    }

    /// <summary>The notehead an accidental stands before: the nearest at its height, a few spaces on at most.</summary>
    private PlacedGlyph? HeadOf(PlacedGlyph accidental, IEnumerable<PlacedGlyph> heads) =>
        heads.Where(head => Math.Abs(head.Y - accidental.Y) < 0.3 * _space && head.X - accidental.Right > -0.3 * _space && head.X - accidental.Right < 5 * _space)
            .OrderBy(head => head.X - accidental.Right).FirstOrDefault();

    /// <summary>
    /// Whether a lone accidental at the start of a bar is a note's and no key: a note stands at its height, and the notes, or the
    /// other accidentals of its chord, begin close after it. A key stands two spaces and more clear of them, in tight print one;
    /// where another accidental follows nearer than that, but not as near as those of one chord, it is a key to doubt.
    /// </summary>
    private bool IsNotes(PlacedGlyph sign, List<PlacedGlyph> heads, List<PlacedGlyph> accidentals, List<(double X, string Text)> doubts)
    {
        PlacedGlyph? next = heads.Concat(accidentals).Where(glyph => glyph.X > sign.X).MinBy(glyph => glyph.X);
        if (next is null || next.X - sign.Right >= _space || HeadOf(sign, heads) is null)
        {
            return false;
        }

        bool sure = next.Glyph.IsNotehead() || next.X - sign.Right < 0.5 * _space;
        if (!sure)
        {
            doubts.Add((sign.X, $"an accidental at x {sign.X:F0} was read as a key and may be a note's"));
        }

        return sure;
    }

    private void PlaceMeters(List<(double X, VectorMeter Meter)> meters, List<double> bounds, List<VectorBar> bars)
    {
        foreach ((double x, VectorMeter meter) in meters)
        {
            // A meter at the system's end, after its last bar line, only warns of the next system's.
            int bar = bounds.FindLastIndex(bound => bound <= x + _space);
            if (bar >= 0 && bar < bars.Count)
            {
                bars[bar].Meter ??= meter;
            }
        }
    }

    private void PlaceClefs(int index, List<(double X, VectorClef Clef)> clefs, List<double> bounds, List<VectorBar> bars)
    {
        VectorClef current = state.ClefOf(index);
        foreach ((double x, VectorClef clef) in clefs)
        {
            int bar = bounds.FindLastIndex(bound => bound <= x);
            if (clef != current && bar >= 0 && bar < bars.Count)
            {
                bars[bar].Clefs.Add(new ClefChange(index, x, clef));
            }

            current = clef;
        }
    }

    private void Spell(int index, List<VectorEvent> events, (List<double> Bounds, List<VectorBar> Bars) cut, List<(int Bar, int Fifths)> keys, Spelling spelling)
    {
        (List<double> bounds, List<VectorBar> bars) = cut;
        for (int bar = 0; bar < bars.Count; bar++)
        {
            int fifths = keys.Last(key => key.Bar <= bar).Fifths;
            if (keys.Any(key => key.Bar == bar) && index == 0)
            {
                bars[bar].Fifths = fifths;
            }

            List<VectorEvent> inBar = [.. events.Where(item => item.X >= bounds[bar] && item.X < bounds[bar + 1])];
            spelling.Bar(inBar, fifths);
            bars[bar].Staves[index].AddRange(inBar);
        }

        spelling.Tie(events);
        state.SetTies(index, spelling.ToNext);
    }
}