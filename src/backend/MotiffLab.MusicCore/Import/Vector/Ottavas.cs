namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A stretch of a staff played an octave or two away from where it is written: from and to x, and the octaves.</summary>
internal readonly record struct Ottava(double From, double To, int Octaves);

/// <summary>
/// Finds the octave lines of a system: an 8 (or 15) above a staff, or below it, followed by a dashed line to where the
/// shift ends. "8va" is the staff's under it and "8vb" the staff's over it; an 8 alone is the nearest staff's. The notes
/// under the line sound an octave (two) higher, or lower when it is below. A line still running at the system's end goes
/// on, with no number, at the next system's start.
/// </summary>
internal static class Ottavas
{
    /// <summary>The octave lines of each staff of the system.</summary>
    /// <param name="page">The page.</param>
    /// <param name="system">The system.</param>
    /// <param name="staves">Every staff of the page: a number nearer another system's staff is that system's.</param>
    /// <param name="state">What carries from the system before.</param>
    public static List<Ottava>[] Find(VectorPage page, VectorSystem system, IReadOnlyList<VectorStaff> staves, ReadingState state)
    {
        double space = system.Space;
        List<Ottava>[] found = [.. system.Staves.Select(_ => new List<Ottava>())];
        foreach (PlacedNumber first in PlacedNumber.Joined(page.Numbers))
        {
            if (first.Value is 8 or 15 && first.X >= system.Left - space && first.X <= system.Right && StaffOf(first, page, system, staves) is { } staff
                && Line(page, first.Right, first.Middle, space, 4) is { } end)
            {
                int octaves = (first.Value == 8 ? 1 : 2) * (first.Middle < system.Staves[staff].Top ? 1 : -1);
                found[staff].Add(new Ottava(first.X, end, octaves));
            }
        }

        for (int staff = 0; staff < system.Staves.Count; staff++)
        {
            Carry(page, system, state, staff, found[staff]);
        }

        return found;
    }

    /// <summary>
    /// The staff of the system an octave line's number is of, by its place there: the nearest on the side its letters name.
    /// Under the last staff some print "8va" for the octave below, so there the other side counts too, at twice its distance.
    /// Null for a number too near or too far from it, or nearer another system's.
    /// </summary>
    private static int? StaffOf(PlacedNumber number, VectorPage page, VectorSystem system, IReadOnlyList<VectorStaff> staves)
    {
        double space = system.Space;
        int side = Side(page, number, space);
        double other = number.Middle > system.Staves[0].Bottom && number.Middle < system.Staves[^1].Top ? double.PositiveInfinity : 2;
        double Away(VectorStaff staff) => Distance(staff, number.Middle)
            * ((side > 0 && staff.Bottom < number.Middle) || (side < 0 && staff.Top > number.Middle) ? other : 1);
        int staff = Enumerable.Range(0, system.Staves.Count).MinBy(index => Away(system.Staves[index]));
        double distance = Away(system.Staves[staff]);
        return distance < 0.5 * space || distance > (side == 0 ? 8 : 14) * space || staves.Any(near => Away(near) < distance) ? null : staff;
    }

    /// <summary>What the letters after the number say: 1 for "va" over the notes, -1 for "vb" (or "va bassa") under them, 0 for none.</summary>
    private static int Side(VectorPage page, PlacedNumber number, double space)
    {
        string word = string.Concat(page.Text.Where(letter => Math.Abs(letter.Y - number.Y) < 2 * space && letter.X > number.X && letter.X < number.Right + (4 * space))
            .OrderBy(letter => letter.X).Select(letter => letter.Value));
        return word.Contains('b', StringComparison.Ordinal) ? -1 : word.StartsWith("va", StringComparison.Ordinal) || word.StartsWith("ma", StringComparison.Ordinal) ? 1 : 0;
    }

    /// <summary>A line carried on from the system before, and whether this system's last line runs on to the next.</summary>
    private static void Carry(VectorPage page, VectorSystem system, ReadingState state, int staff, List<Ottava> found)
    {
        double space = system.Space;
        VectorStaff near = system.Staves[staff];
        int carried = state.OttavaOf(staff);
        if (carried != 0)
        {
            double y = carried > 0 ? near.Top : near.Bottom;
            Stroke? start = page.Horizontal.Where(line => line.X0 >= system.Left - space && line.X0 < system.Left + (12 * space)
                    && Math.Abs(line.Y0 - y) > space && Math.Abs(line.Y0 - y) < 8 * space && (line.Y0 < y) == (carried > 0)
                    && !found.Any(ottava => ottava.From < line.X1))
                .OrderBy(line => line.X0).Cast<Stroke?>().FirstOrDefault();
            if (start is { } line && Line(page, line.X0, line.Y0, space, 0.5) is { } end)
            {
                found.Insert(0, new Ottava(system.Left, end, carried));
            }
        }

        Ottava? last = found.Count > 0 ? found[^1] : null;
        state.SetOttava(staff, last is { } open && open.To >= system.BarLines.DefaultIfEmpty(system.Right).Max() - space ? open.Octaves : 0);
    }

    /// <summary>Where a dashed line starting within <paramref name="reach"/> spaces after x, at height y, ends; null when none starts there.</summary>
    private static double? Line(VectorPage page, double x, double y, double space, double reach)
    {
        List<Stroke> dashes = [.. page.Horizontal.Where(line => Math.Abs(line.Y0 - y) < 0.8 * space && line.X1 > x).OrderBy(line => line.X0)];
        double? end = null;
        foreach (Stroke dash in dashes)
        {
            double from = end ?? x;
            if (dash.X0 - from > (end is null ? reach : 2) * space || dash.X0 < x - (0.5 * space))
            {
                if (end is not null)
                {
                    break;
                }

                continue;
            }

            end = Math.Max(end ?? dash.X1, dash.X1);
        }

        return end;
    }

    private static double Distance(VectorStaff staff, double y) => y < staff.Top ? staff.Top - y : y > staff.Bottom ? y - staff.Bottom : 0;
}