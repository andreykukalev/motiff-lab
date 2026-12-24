namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// The augmentation dots of a staff: which notes and rests each lengthens. A dot printed over or under a notehead is a
/// staccato, and two dots around the middle line beside a bar line are a repeat's: neither lengthens a note.
/// </summary>
internal sealed class Dots(VectorStaff staff, IReadOnlyList<double> barLines)
{
    private readonly double _space = staff.Space;

    /// <summary>
    /// Gives the dots to the notes and rests they follow, a column of dots at a time from the left. In a column each head
    /// takes one dot at most, the one at its height before one half a space off it, so where the heads of two voices
    /// stand together each voice gets its own: Sibelius prints a dot a head there, two in one place for a unison. The one
    /// dot of a head two voices share is of both when they write it alike, else of the one its beam shows dotted, else of the longer note.
    /// </summary>
    public void Assign(IReadOnlyList<PlacedGlyph> glyphs, IReadOnlyList<VectorEvent> events)
    {
        PlacedGlyph[] dots = [.. glyphs.Where(glyph => glyph.Glyph == MusicGlyph.AugmentationDot)];
        foreach (List<PlacedGlyph> column in Columns([.. dots.Where(dot => !IsRepeat(dot, dots) && !IsStaccato(dot, events))]))
        {
            var taken = new HashSet<(VectorEvent, PlacedGlyph?)>();
            var dotted = new Dictionary<VectorEvent, double>();
            foreach ((PlacedGlyph dot, VectorEvent item, PlacedGlyph? head) in Pairs(column, events))
            {
                if (column.Contains(dot) && taken.Add((item, head)))
                {
                    column.Remove(dot);
                    dotted[item] = Math.Max(dot.Right, dotted.GetValueOrDefault(item));
                }
            }

            foreach (VectorEvent other in events.Where(other => !dotted.ContainsKey(other)).ToList())
            {
                if (dotted.Keys.FirstOrDefault(item => item.Written == other.Written && item.Heads.Exists(head => other.Heads.Exists(own => own.IsAt(head, 0.2 * _space)))) is { } shared)
                {
                    dotted[other] = dotted[shared];
                }
            }

            foreach ((VectorEvent item, double right) in dotted)
            {
                item.Dots++;
                item.DotsRight = right;
            }
        }
    }

    /// <summary>
    /// Every dot of a column with every head or rest it may follow, the likeliest first: a main note before a grace note, the
    /// voice's last note before the dot, a head at the dot's height before one half a space off, then the nearest.
    /// </summary>
    private List<(PlacedGlyph Dot, VectorEvent Item, PlacedGlyph? Head)> Pairs(List<PlacedGlyph> column, IReadOnlyList<VectorEvent> events) =>
        [.. column.SelectMany(dot => events.Where(item => Follows(dot, item))
                .SelectMany(item => (item.Rest ? [null] : item.Heads.Cast<PlacedGlyph?>()).Select(head => (Dot: dot, Item: item, Head: head))))
            .Select(pair => (Pair: pair, Off: Math.Abs((pair.Head?.Y ?? pair.Item.RestY) - pair.Dot.Y) / _space))
            .Where(option => option.Off < (option.Pair.Head is null ? 1.0 : 0.7))
            .OrderBy(option => option.Pair.Item.Grace ? 1 : 0).ThenBy(option => events.Any(next => IsNext(next, option.Pair.Item, option.Pair.Dot)) ? 1 : 0)
            .ThenBy(option => option.Off < 0.25 ? 0 : 1)
            .ThenBy(option => Math.Round((option.Pair.Dot.X - option.Pair.Item.Right) / _space, 1))
            .ThenBy(option => IsDottedByItsBeam(option.Pair.Item, events) ? 0 : 1).ThenByDescending(option => option.Pair.Item.Written)
            .Select(option => option.Pair)];

    /// <summary>Whether a note's beam leaves it a dot's time to fill: it starts on a beat of the beam and a single note half as long follows.</summary>
    private static bool IsDottedByItsBeam(VectorEvent item, IReadOnlyList<VectorEvent> events)
    {
        if (item.Beam < 0)
        {
            return false;
        }

        List<VectorEvent> beam = [.. events.Where(note => note.Beam == item.Beam).OrderBy(note => note.X)];
        int at = beam.IndexOf(item);
        return beam.Take(at).Sum(note => note.Dots > 0 ? note.Written * 3 / 2 : note.Written) % (2 * item.Written) == 0
            && beam.Count > at + 1 && beam[at + 1].Written * 2 == item.Written && (beam.Count == at + 2 || beam[at + 2].Written != beam[at + 1].Written);
    }

    /// <summary>Whether another note of the item's voice, a head's width on at least, stands nearer the dot at its height; one with
    /// its stem the other way is of the item's voice where it is further on than a voice is set aside.</summary>
    private bool IsNext(VectorEvent next, VectorEvent item, PlacedGlyph dot) => !next.Grace && !next.Rest && next.Right > item.Right + ((next.StemUp == item.StemUp ? 1.5 : 1.9) * _space)
        && Follows(dot, next) && next.Heads.Exists(head => Math.Abs(head.Y - dot.Y) < 0.7 * _space);

    /// <summary>Whether a dot stands close after a note or rest, or close after the dot it already has.</summary>
    private bool Follows(PlacedGlyph dot, VectorEvent item) => item.DotsRight is { } last
        ? dot.X - last > 0.1 * _space && dot.X - last < 1.2 * _space
        : dot.X - item.Right > -0.1 * _space && dot.X - item.Right < 2.6 * _space;

    private List<List<PlacedGlyph>> Columns(IReadOnlyList<PlacedGlyph> dots)
    {
        var columns = new List<List<PlacedGlyph>>();
        foreach (PlacedGlyph dot in dots.OrderBy(dot => dot.X))
        {
            if (columns.Count > 0 && dot.X - columns[^1][0].X < 0.3 * _space)
            {
                columns[^1].Add(dot);
            }
            else
            {
                columns.Add([dot]);
            }
        }

        return columns;
    }

    private bool IsRepeat(PlacedGlyph dot, PlacedGlyph[] dots) =>
        barLines.Any(x => Math.Abs(dot.X - x) < 1.2 * _space) && Math.Abs(Math.Abs(dot.Y - staff.Lines[2]) - (_space / 2)) < 0.2 * _space
        && dots.Any(other => Math.Abs(other.X - dot.X) < 0.1 * _space && Math.Abs(Math.Abs(other.Y - dot.Y) - _space) < 0.2 * _space);

    /// <summary>
    /// Whether a dot stands over or under a note, at the middle of a head or past the stem's tip, clear of the heads, and is
    /// no other's: neither close after a head at its height nor, further from the heads it stands over than a staccato, after
    /// the flag of one.
    /// </summary>
    private bool IsStaccato(PlacedGlyph dot, IReadOnlyList<VectorEvent> events)
    {
        double middle = (dot.X + dot.Right) / 2;
        double off = events.Where(item => !item.Rest
            && (item.Heads.Any(head => Math.Abs(((head.X + head.Right) / 2) - middle) < 0.35 * _space) || (item.StemX is { } stem && Math.Abs(stem - middle) < 0.2 * _space && IsPastTip(dot, item))))
            .Select(item => item.Heads.Min(head => Math.Abs(head.Y - dot.Y)) / _space).Where(off => off > 0.7).DefaultIfEmpty(0).Min();
        return off > 0 && !events.Any(item => !item.Grace && item.Heads.Any(head => Math.Abs(head.Y - dot.Y) < 0.7 * _space
            && dot.X > head.Right && dot.X - head.Right < (off > 1.7 && IsFlaggedUp(item) ? 1.5 : 0.6) * _space));
    }

    private static bool IsFlaggedUp(VectorEvent item) => item.StemUp == true && item.Beam < 0 && item.Written < 480;

    /// <summary>Whether a dot stands beyond the tip of a note's stem; one beside the stem, or over the head, is another voice's.</summary>
    private static bool IsPastTip(PlacedGlyph dot, VectorEvent item) => item.StemUp == true ? dot.Y < item.Tip : dot.Y > item.Tip;
}