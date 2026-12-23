namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// The notes, chords and rests of one staff: noteheads joined by the stem they share, their length from the notehead, the
/// beams across the stem or the flag at its tip, and the dots after them.
/// </summary>
internal sealed class Chords(VectorPage page, VectorStaff staff, int index, IReadOnlyList<double> barLines, double normalSize)
{
    private readonly double _space = staff.Space;

    /// <summary>What could not be placed: where it is printed, and in words for the page report.</summary>
    public List<(double X, string Text)> Issues { get; } = [];

    /// <summary>The events of the staff, left to right; spelling and timing come later.</summary>
    public List<VectorEvent> Read(IReadOnlyList<PlacedGlyph> glyphs)
    {
        // A flag hangs at its stem's tip, which may stand nearer the next staff: flags are looked for on the whole page.
        List<PlacedGlyph> flags = [.. page.Glyphs.Where(glyph => glyph.Glyph.IsFlag())];
        var events = new List<VectorEvent>();
        PlacedGlyph[] noteheads = [.. glyphs.Where(glyph => glyph.Glyph.IsNotehead())];
        foreach (PlacedGlyph head in noteheads.Where(IsStemless))
        {
            events.Add(Note(head.Glyph, [head], null, 0));
        }

        (Dictionary<Stroke, List<PlacedGlyph>> stems, List<PlacedGlyph> without) = new Stems(page, staff, barLines, normalSize).Join([.. noteheads.Where(head => !IsStemless(head))]);
        Issues.AddRange(without.Select(head => (head.X, $"a notehead at x {head.X:F0} has no stem")));
        foreach ((Stroke stem, List<PlacedGlyph> heads) in stems)
        {
            events.Add(Stemmed(stem, heads, flags));
        }

        foreach (PlacedGlyph rest in glyphs.Where(glyph => glyph.Glyph.IsRest()))
        {
            events.Add(new VectorEvent
            {
                X = rest.X,
                Anchor = rest.X,
                Staff = index,
                Rest = true,
                Glyph = rest.Glyph,
                Right = rest.Right,
                RestY = rest.Y,
                WholeBar = rest.Glyph == MusicGlyph.RestWhole,
            });
        }

        NotGrace(events);
        new Dots(staff, barLines).Assign(glyphs, events);
        return [.. events.OrderBy(item => item.X)];
    }

    private VectorEvent Stemmed(Stroke stem, List<PlacedGlyph> heads, List<PlacedGlyph> flags)
    {
        double lowest = heads.Max(head => head.Y), highest = heads.Min(head => head.Y);
        bool up = Math.Abs(stem.Y1 - lowest) < Math.Abs(stem.Y0 - highest);
        double tip = up ? stem.Y0 : stem.Y1;
        (int beams, int beam) = Beams(stem.X0, tip, up);
        foreach (PlacedGlyph flag in flags.Where(flag => Math.Abs(flag.X - stem.X0) < 0.5 * _space && Math.Abs(flag.Y - tip) < 1.2 * _space))
        {
            // A stem with a flag is on no beam: a grace note's may reach the beam of the notes it stands among.
            (beams, beam) = (Math.Max(beam < 0 ? beams : 0, flag.Glyph.FlagCount()), -1);
        }

        VectorEvent note = Note(heads[0].Glyph, heads, up, beams);
        double width = heads.Max(head => head.Right - head.X);
        return new VectorEvent
        {
            X = note.X,
            Anchor = up ? stem.X0 - width : stem.X0,
            Staff = note.Staff,
            Glyph = note.Glyph,
            Heads = note.Heads,
            StemUp = note.StemUp,
            Beams = note.Beams,
            Grace = note.Grace,
            Right = note.Right,
            StemX = stem.X0,
            Tip = tip,
            Beam = beam,
        };
    }

    private VectorEvent Note(MusicGlyph glyph, List<PlacedGlyph> heads, bool? up, int beams)
    {
        List<PlacedGlyph> ordered = [.. heads.OrderByDescending(head => head.Y)];
        return new VectorEvent
        {
            X = heads.Min(head => head.X),
            Anchor = heads.Min(head => head.X),
            Staff = index,
            Glyph = glyph,
            Heads = ordered,
            StemUp = up,
            Beams = beams,
            Grace = heads.Max(head => head.Size) < 0.85 * normalSize,
            Right = heads.Max(head => head.Right),
        };
    }

    /// <summary>The beams across a stem near its tip: filled shapes a beam thick, the first at the tip, the rest toward the heads.</summary>
    /// <returns>How many, and the one at the tip (its place in the page's shapes, -1 for none).</returns>
    private (int Count, int Outer) Beams(double x, double tip, bool up)
    {
        int count = 0, outer = -1;
        double nearest = double.MaxValue;
        for (int index = 0; index < page.Quads.Count; index++)
        {
            Quad beam = page.Quads[index];
            if (x < beam.Left - 0.6 || x > beam.Right + 0.6 || beam.Thickness < 0.25 * _space || beam.Thickness > 0.8 * _space)
            {
                continue;
            }

            double along = (beam.MiddleAt(x) - tip) * (up ? 1 : -1);
            if (along > -0.3 * _space && along < 3.2 * _space)
            {
                count++;
                if (along < nearest)
                {
                    nearest = along;
                    outer = index;
                }
            }
        }

        return (Math.Min(count, 4), outer);
    }

    private static bool IsStemless(PlacedGlyph head) => head.Glyph is MusicGlyph.NoteheadWhole or MusicGlyph.NoteheadDoubleWhole;

    /// <summary>Small notes under one beam with a full-sized one are a run in time, printed small, not grace notes.</summary>
    private static void NotGrace(List<VectorEvent> events)
    {
        foreach (IGrouping<int, VectorEvent> beam in events.Where(item => item.Beam >= 0).GroupBy(item => item.Beam).Where(beam => beam.Any(item => !item.Grace)))
        {
            foreach (VectorEvent item in beam)
            {
                item.Grace = false;
            }
        }
    }
}