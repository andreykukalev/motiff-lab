namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A stretch of a staff played an octave or two away from where it is written: from and to x, the octaves, and whether a hook ends it there.</summary>
internal readonly record struct Ottava(double From, double To, int Octaves, bool Hooked);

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
            if (first.Value is 8 or 15 && first.X >= system.Left - space && first.X <= system.Right && Line(page, first.Right, first.Middle, space, 4) is { } line
                && StaffOf(first, line, page, system, staves) is { } staff)
            {
                int octaves = (first.Value == 8 ? 1 : 2) * (first.Middle < system.Staves[staff].Top ? 1 : -1);
                found[staff].Add(new Ottava(first.X, line.X1, octaves, Hook(page, line, space) != 0));
            }
        }

        for (int staff = 0; staff < system.Staves.Count; staff++)
        {
            Carry(page, system, state, staff, found[staff]);
        }

        return found;
    }

    /// <summary>Whether a number is an octave line's, no tuplet's: it is drawn as that sign, or the line's letters stand right after an 8 or a 15.</summary>
    public static bool IsSign(VectorPage page, PlacedNumber number, double space) => number.OctaveSign || (number.Value is 8 or 15
        && page.Text.Any(letter => letter.Value is 'v' or 'm' or 'b' or 'a' && Math.Abs(letter.Y - number.Y) < space && Math.Abs(letter.X - number.Right) < 0.6 * space));

    /// <summary>
    /// The staff of the system an octave line is of, by its place there: the nearest on the side its hook points to. A line
    /// with no hook, running on to the next system, is of the nearest on the side its letters name; under the last staff some
    /// print "8va" for the octave below, so there the other side counts too, at twice its distance. Null for a number too
    /// near or too far from the staff, or nearer another system's.
    /// </summary>
    private static int? StaffOf(PlacedNumber number, Stroke line, VectorPage page, VectorSystem system, IReadOnlyList<VectorStaff> staves)
    {
        double space = system.Space;
        int hook = Hook(page, line, space), side = hook != 0 ? hook : Side(page, number, space);
        double other = hook != 0 || (number.Middle > system.Staves[0].Bottom && number.Middle < system.Staves[^1].Top) ? double.PositiveInfinity : 2;
        double Away(VectorStaff staff) => Distance(staff, number.Middle)
            * ((side > 0 && staff.Bottom < number.Middle) || (side < 0 && staff.Top > number.Middle) ? other : 1);
        int staff = Enumerable.Range(0, system.Staves.Count).MinBy(index => Away(system.Staves[index]));
        double distance = Away(system.Staves[staff]);
        return distance < 0.5 * space || distance > (side == 0 ? 8 : 14) * space || staves.Any(near => Away(near) < distance) ? null : staff;
    }

    /// <summary>Where the hook that ends an octave line points: 1 down to the notes under it, -1 up to those over it, 0 for no hook.</summary>
    private static int Hook(VectorPage page, Stroke line, double space)
    {
        foreach (Stroke hook in page.Vertical.Where(hook => Math.Abs(hook.X0 - line.X1) < 0.6 * space && hook.Y1 - hook.Y0 > 0.4 * space && hook.Y1 - hook.Y0 < 2.5 * space))
        {
            if (Math.Abs(hook.Y0 - line.Y1) < 0.2 * space)
            {
                return 1;
            }

            if (Math.Abs(hook.Y1 - line.Y1) < 0.2 * space)
            {
                return -1;
            }
        }

        return 0;
    }

    /// <summary>What the letters after the number say: 1 for "va" over the notes, -1 for "vb" (or "va bassa") under them, 0 for none.</summary>
    private static int Side(VectorPage page, PlacedNumber number, double space)
    {
        string word = string.Concat(page.Text.Where(letter => Math.Abs(letter.Y - number.Y) < space && letter.X > number.X && letter.X < number.Right + (4 * space))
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
                    && !found.Any(ottava => ottava.From < line.X1) && !IsLedger(page, line, space))
                .OrderBy(line => line.X0).Cast<Stroke?>().FirstOrDefault();
            if (start is { } from && Line(page, from.X0, from.Y0, space, 0.5) is { } line)
            {
                found.Insert(0, new Ottava(system.Left, line.X1, carried, Hook(page, line, space) != 0));
            }
        }

        Ottava? last = found.Count > 0 ? found[^1] : null;
        state.SetOttava(staff, last is { Hooked: false } open && open.To >= system.BarLines.DefaultIfEmpty(system.Right).Max() - space ? open.Octaves : 0);
    }

    /// <summary>
    /// The last dash, or the one a hook ends, of a dashed line starting within <paramref name="reach"/> spaces after x, at
    /// height y; null when none starts there. Where another line starts close by, a tuplet's bracket say, it is the dashed
    /// one, else the longest.
    /// </summary>
    private static Stroke? Line(VectorPage page, double x, double y, double space, double reach)
    {
        List<Stroke> near = [.. page.Horizontal.Where(line => Math.Abs(line.Y0 - y) < 0.8 * space && line.X1 > x && line.X0 >= x - (0.5 * space) && !IsLedger(page, line, space)).OrderBy(line => line.X0)];
        return near.TakeWhile(first => first.X0 - x <= reach * space).Select(first => Dashes(page, near.FindAll(dash => Math.Abs(dash.Y0 - first.Y0) < 0.2 * space), space))
            .OrderByDescending(line => line.Count >= 3).ThenByDescending(line => line.End.X1).Select(line => (Stroke?)line.End).FirstOrDefault();
    }

    /// <summary>Whether a stroke is a notehead's ledger line: it runs past the head on both sides, or is one of a stack of such lines.</summary>
    private static bool IsLedger(VectorPage page, Stroke line, double space) => line.Length < 3 * space && page.Horizontal.Any(other =>
        Math.Abs(other.X0 - line.X0) < 0.1 * space && Math.Abs(other.X1 - line.X1) < 0.1 * space && Math.Abs(other.Y0 - line.Y0) < 5 * space
        && page.Glyphs.Any(head => head.Glyph.IsNotehead() && head.X > line.X0 && head.Right < line.X1 && Math.Abs(head.Y - other.Y0) < 0.6 * space));

    /// <summary>How many dashes at one height, from the first, make one line, and the one it ends with: at a hook or before a wide gap.</summary>
    private static (int Count, Stroke End) Dashes(VectorPage page, List<Stroke> dashes, double space)
    {
        (int Count, Stroke End) line = (1, dashes[0]);
        foreach (Stroke dash in dashes.Skip(1))
        {
            if (Hook(page, line.End, space) != 0 || dash.X0 - line.End.X1 > 2 * space)
            {
                break;
            }

            line = (line.Count + 1, line.End.X1 > dash.X1 ? line.End : dash);
        }

        return line;
    }

    private static double Distance(VectorStaff staff, double y) => y < staff.Top ? staff.Top - y : y > staff.Bottom ? y - staff.Bottom : 0;
}