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
        StaffGlyphs[] staves = [.. glyphsByStaff.Select((glyphs, index) => GlyphsOf(index, [.. glyphs.OrderBy(glyph => glyph.X)]))];
        Keys[] keys = Keys.Find([.. staves.Select((staff, index) => KeySignsOf(staff, index, bounds))], bars.Count, _space);
        List<VectorEvent> events = [.. staves.SelectMany(staff => staff.Events)];
        LeaveOthersBeams(events);
        Tuplets.Mark(page, system, events);
        for (int staff = 0; staff < system.Staves.Count; staff++)
        {
            ReadStaff(staff, staves[staff], keys[staff], bounds, bars, ottavas[staff]);
        }

        PlaceTempos(bounds, bars);

        // The narrow gap between the two lines of a repeat or a double bar line is no bar.
        List<VectorBar> read = [.. bars.Where((bar, index) => bar.Meter is not null || bar.Staves.Any(events => events.Count > 0)
            || bounds[index + 1] - bounds[index] > 6 * _space)];
        if (read.Count > 0)
        {
            read[0].StartsLine = true;
            // What follows a last bar line may be the signs that warn of the next line's, and no bar.
            read[^1].IsOpen = system.IsOpen && bounds[^1] == system.Right && read[^1] == bars[^1];
        }

        return read;
    }

    /// <summary>
    /// Takes off a beam the notes whose stem only reaches into it from the other staff: of two notes that start together, the
    /// beam is that of the one whose stem is at its end, or in its middle of the one whose staff has more of its notes.
    /// </summary>
    private void LeaveOthersBeams(List<VectorEvent> events)
    {
        double ToEnd(VectorEvent item) => Math.Min(Math.Abs(item.StemX!.Value - page.Quads[item.Beam].Left), Math.Abs(item.StemX!.Value - page.Quads[item.Beam].Right));
        bool IsOthers(VectorEvent item, VectorEvent other, IEnumerable<VectorEvent> beam) => Math.Min(ToEnd(item), ToEnd(other)) < 0.5 * _space
            ? ToEnd(other) < ToEnd(item) - (0.5 * _space)
            : Math.Abs(other.StemX!.Value - item.StemX!.Value) > 0.5 * _space && beam.Sum(note => note.Staff == other.Staff ? 1 : note.Staff == item.Staff ? -1 : 0) > 0;
        List<VectorEvent> strangers = [.. events.Where(item => item.Beam >= 0).GroupBy(item => item.Beam).SelectMany(beam => beam.Where(item => beam.Any(other =>
            other.Staff != item.Staff && Math.Abs(other.Anchor - item.Anchor) < 0.5 * _space && IsOthers(item, other, beam))))];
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
        if (system.IsOpen)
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
    /// Whether all between two bar lines is a key, or after the last one a key, a meter or a clef, from line to line. In a
    /// wider cell something stands that is not read, a repeated bar's sign say: that is a bar, and an empty one is doubted.
    /// </summary>
    private bool OnlySigns(IReadOnlyList<List<PlacedGlyph>> glyphsByStaff, double from, double to, bool last)
    {
        List<PlacedGlyph> inside = [.. glyphsByStaff.SelectMany(glyphs => glyphs).Where(glyph => glyph.X > from && glyph.X < to)];
        double read = from;
        // A meter's digits, not a number over the staff, as a rest of many bars has.
        List<double> meters = last ? [.. glyphsByStaff.SelectMany((glyphs, staff) => Signatures.Meters([.. glyphs.Where(inside.Contains)], system.Staves[staff], normalSize)).Select(meter => meter.X)] : [];
        foreach (PlacedGlyph sign in inside.Where(glyph => glyph.Glyph.IsAccidental() || (last && (glyph.Glyph.IsClef() || (glyph.Glyph.IsMeter() && meters.Exists(x => glyph.X >= x - (0.1 * _space) && glyph.X < x + (4 * _space))))))
            .OrderBy(glyph => glyph.X).TakeWhile(sign => sign.X - read < 5 * _space))
        {
            read = Math.Max(read, sign.Right);
        }

        return read > from && !inside.Any(glyph => glyph.Glyph.IsNotehead() || glyph.Glyph.IsRest()) && to - read < 5 * _space;
    }

    /// <summary>What a staff prints, before its keys are told from its notes' accidentals.</summary>
    private sealed record StaffGlyphs(VectorStaff Staff, List<PlacedGlyph> Glyphs, List<PlacedGlyph> Heads, List<PlacedGlyph> Accidentals,
        List<(double X, VectorClef Clef)> Clefs, VectorClef Before, Chords Chords, List<VectorEvent> Events)
    {
        public VectorClef ClefAt(double x) => Clefs.FindLastIndex(clef => clef.X <= x) is int at and >= 0 ? Clefs[at].Clef : Before;
    }

    private StaffGlyphs GlyphsOf(int index, List<PlacedGlyph> glyphs)
    {
        VectorStaff staff = system.Staves[index];
        var chords = new Chords(page, staff, index, system.BarLines, normalSize);
        return new StaffGlyphs(staff, glyphs, [.. glyphs.Where(glyph => glyph.Glyph.IsNotehead())], [.. glyphs.Where(glyph => glyph.Glyph.IsAccidental())],
            [.. glyphs.Where(glyph => glyph.Glyph.IsClef()).Select(glyph => (glyph.X, VectorClef.Of(glyph.Glyph, staff, glyph.Y)))], state.ClefOf(index), chords, chords.Read(glyphs));
    }

    /// <summary>The signs at the start of each bar of a staff that may be its key.</summary>
    private KeyStaff KeySignsOf(StaffGlyphs read, int index, List<double> bounds)
    {
        List<double> meters = [.. Signatures.Meters(read.Glyphs, read.Staff, normalSize).Select(meter => meter.X)];
        KeySigns? At(int bar)
        {
            double start = bar == 0 ? StartOfSystem(read.Glyphs, read.Clefs, read.Events) : bounds[bar];
            // A key stands before the meter and the first note.
            double end = read.Events.Select(item => item.X).Concat(meters).Where(x => x >= bounds[bar]).DefaultIfEmpty(bounds[bar + 1]).Min();
            return Signatures.Key(read.Accidentals.Where(glyph => glyph.X < end), read.Heads, read.Staff, read.ClefAt(start), start);
        }

        return new KeyStaff(read.Heads, read.Accidentals, [.. Enumerable.Range(0, bounds.Count - 1).Select(At)], state.Fifths.Count > 0 ? state.FifthsOf(index) : null);
    }

    /// <summary>The key printed after the last bar line, which warns of the next system's; null for none.</summary>
    private static int? WarnedOf(StaffGlyphs read, double end) =>
        Signatures.Key(read.Accidentals.Where(glyph => glyph.X > end), [], read.Staff, read.ClefAt(end), end) is { } signs ? signs.Direction * signs.Signs.Count : null;

    private void ReadStaff(int index, StaffGlyphs read, Keys keys, List<double> bounds, List<VectorBar> bars, List<Ottava> ottavas)
    {
        (VectorStaff staff, List<PlacedGlyph> glyphs, List<PlacedGlyph> heads, List<PlacedGlyph> accidentals, List<(double X, VectorClef Clef)> clefs, _, Chords chords, List<VectorEvent> events) = read;
        foreach ((int bar, double x) in keys.Guesses)
        {
            Issues.Add($"staff {index + 1}: whether the accidentals at x {x:F0} are a key or a note's is a guess");
            foreach (int held in keys.HeldFrom(bar, bars.Count))
            {
                bars[held].Doubtful = true;
            }
        }

        Dictionary<PlacedGlyph, MusicGlyph> written = Attach(accidentals.Where(glyph => !keys.Glyphs.Contains(glyph)), heads, staff, bounds[^1], chords.Issues);
        PlaceMeters(Signatures.Meters(glyphs, staff, normalSize), bounds, bars);
        TieMap ties = Ties.Find(page, staff, heads, events, bounds, MetersOf(bars));
        PlaceClefs(index, clefs, bounds, bars);
        PlaceFermatas(glyphs, events);
        int Octaves(double x) => ottavas.Where(ottava => x >= ottava.From - (0.5 * _space) && x <= ottava.To + (0.5 * _space)).Sum(ottava => ottava.Octaves);
        Spell(index, events, (bounds, bars), keys, new Spelling(staff, written, ties, (read.ClefAt, Octaves)) { FromBefore = state.TiesOf(index) });
        foreach ((double x, string text) in chords.Issues.Concat(ties.Unsure.Select(unsure => (unsure.Tie.From!.X, $"a curve at x {unsure.Tie.From.X:F0} was read as a {(unsure.Read ? "tie and may be a slur" : "slur and may be a tie")}"))))
        {
            Issues.Add($"staff {index + 1}: {text}");
            bars[Math.Clamp(bounds.FindLastIndex(bound => bound <= x), 0, bars.Count - 1)].Doubtful = true;
        }

        state.Set(index, clefs.Count > 0 ? clefs[^1].Clef : state.ClefOf(index), WarnedOf(read, bounds[^1]) ?? keys.Starts[^1].Fifths);
    }

    /// <summary>Where a system's key signature may start: after the clef that opens it, or at its left edge.</summary>
    private double StartOfSystem(List<PlacedGlyph> glyphs, List<(double X, VectorClef Clef)> clefs, List<VectorEvent> events)
    {
        double firstEvent = events.Count > 0 ? events[0].X : system.Right;
        PlacedGlyph? opening = glyphs.FirstOrDefault(glyph => glyph.Glyph.IsClef() && glyph.X < firstEvent);
        return opening?.Right ?? (clefs.Count > 0 && clefs[0].X < firstEvent ? clefs[0].X : system.Left);
    }

    /// <summary>
    /// The accidental written before each notehead: the nearest one to its left at its height. One that fits no head,
    /// over a trill say or an editor's over the note, is added to <paramref name="unplaced"/>; a natural that only goes back
    /// from a double sharp or flat to the sign beside it (♮♯) is no note's.
    /// </summary>
    private Dictionary<PlacedGlyph, MusicGlyph> Attach(IEnumerable<PlacedGlyph> accidentals, List<PlacedGlyph> heads, VectorStaff staff, double end, List<(double X, string Text)> unplaced)
    {
        var written = new Dictionary<PlacedGlyph, MusicGlyph>();
        var placed = new List<(PlacedGlyph Sign, PlacedGlyph Head)>();
        foreach (PlacedGlyph accidental in accidentals.OrderByDescending(glyph => glyph.X))
        {
            PlacedGlyph? found = Keys.NoteOf(accidental, heads.Where(head => !written.ContainsKey(head)), _space);
            if (OnlyCancels(accidental, found, placed))
            {
                continue;
            }

            if (found is { } head)
            {
                written[head] = accidental.Glyph;
                placed.Add((accidental, head));
            }
            else if (accidental.X < end)
            {
                unplaced.Add((accidental.X, $"an accidental at x {accidental.X:F0} is before no notehead"));
            }
        }

        return written;
    }

    /// <summary>
    /// Whether a natural stands close before a sharp or a flat at its height, as older engraving goes back from a double one,
    /// and not before a second note in the same column (F♮ and F♯ struck together).
    /// </summary>
    private bool OnlyCancels(PlacedGlyph sign, PlacedGlyph? found, List<(PlacedGlyph Sign, PlacedGlyph Head)> placed) =>
        sign.Glyph == MusicGlyph.AccidentalNatural && placed.Any(next => next.Sign.Glyph is MusicGlyph.AccidentalSharp or MusicGlyph.AccidentalFlat
            && Math.Abs(next.Sign.Y - sign.Y) < 0.3 * _space && Math.Abs(next.Sign.X - sign.Right) < 0.5 * _space
            && (found is null || Math.Abs(found.X - next.Head.X) > 1.6 * _space));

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

    /// <summary>The meter in force in each bar.</summary>
    private List<VectorMeter> MetersOf(List<VectorBar> bars)
    {
        VectorMeter meter = state.Meter ?? new VectorMeter(4, 4);
        return [.. bars.Select(bar => meter = bar.Meter ?? meter)];
    }

    /// <summary>Puts each metronome mark over the system at the note or rest nearest to where it begins, in its bar.</summary>
    private void PlaceTempos(List<double> bounds, List<VectorBar> bars)
    {
        foreach (PrintedTempo tempo in PrintedTempos.Over(page, system, pageStaves))
        {
            VectorBar bar = bars[Math.Clamp(bounds.FindLastIndex(bound => bound <= tempo.X + _space), 0, bars.Count - 1)];
            if (bar.Staves.SelectMany(static events => events).Where(static item => !item.Grace).MinBy(item => Math.Abs(item.X - tempo.X)) is { } at)
            {
                bar.Tempos.Add((at, tempo));
            }
        }
    }

    /// <summary>Gives each fermata of a staff to the note or rest it stands over or under; one between notes, over a bar line say, is no note's.</summary>
    private void PlaceFermatas(List<PlacedGlyph> glyphs, List<VectorEvent> events)
    {
        foreach (PlacedGlyph fermata in glyphs.Where(static glyph => glyph.Glyph.IsFermata()))
        {
            double middle = (fermata.X + fermata.Right) / 2;
            double Away(VectorEvent item) => Math.Abs(((item.X + item.Right) / 2) - middle);
            if (events.Where(static item => !item.Grace).MinBy(Away) is { } held && Away(held) < 1.5 * _space)
            {
                held.Fermatas.Add(fermata.Glyph);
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

    private void Spell(int index, List<VectorEvent> events, (List<double> Bounds, List<VectorBar> Bars) cut, Keys keys, Spelling spelling)
    {
        (List<double> bounds, List<VectorBar> bars) = cut;
        for (int bar = 0; bar < bars.Count; bar++)
        {
            int fifths = keys.At(bar);
            if (keys.Starts.Exists(key => key.Bar == bar) && index == 0)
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