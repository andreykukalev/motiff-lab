namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A staff of a system as its keys are read: what is printed there, and what it brings from the system before.</summary>
/// <param name="Heads">Its noteheads.</param>
/// <param name="Accidentals">Its accidentals, those of a key and those of notes.</param>
/// <param name="Signs">The run of signs that may be a key at the start of each bar (<see cref="Signatures.Key"/>).</param>
/// <param name="Carried">The key in force before the system, or the one its end warns of, in fifths; null in the first one.</param>
internal sealed record KeyStaff(IReadOnlyList<PlacedGlyph> Heads, IReadOnlyList<PlacedGlyph> Accidentals, IReadOnlyList<KeySigns?> Signs, int? Carried);

/// <summary>
/// The keys of one staff of a system, told from the accidentals of the notes right after them. A key is printed on every
/// staff, so where its last signs may be a note's, the other staves say; where they do not, how close the notes begin does,
/// and all the key holds for is doubted.
/// </summary>
internal sealed class Keys
{
    /// <summary>What signs may be read as: a key and the signs it is printed with, or no key.</summary>
    private sealed record Reading(int? Fifths, List<PlacedGlyph> Glyphs)
    {
        public static readonly Reading None = new(null, []);
    }

    /// <summary>The bars a key starts at, the first bar always among them, and its fifths.</summary>
    public List<(int Bar, int Fifths)> Starts { get; } = [];

    /// <summary>The signs that are a key's, no note's.</summary>
    public HashSet<PlacedGlyph> Glyphs { get; } = [];

    /// <summary>The signs whose reading is a guess, by their x, and the bar they stand in.</summary>
    public List<(int Bar, double X)> Guesses { get; } = [];

    /// <summary>The key in force in a bar.</summary>
    public int At(int bar) => Starts.Last(key => key.Bar <= bar).Fifths;

    /// <summary>The bars a guess holds for: up to the staff's next key.</summary>
    public IEnumerable<int> HeldFrom(int bar, int bars) => Enumerable.Range(bar, Starts.Select(key => key.Bar).Where(next => next > bar).DefaultIfEmpty(bars).Min() - bar);

    /// <summary>The keys of each staff of a system of so many bars.</summary>
    public static Keys[] Find(IReadOnlyList<KeyStaff> staves, int bars, double space)
    {
        Keys[] found = [.. staves.Select(_ => new Keys())];
        for (int bar = 0; bar < bars; bar++)
        {
            List<Reading>[] readings = [.. staves.Select((staff, index) => Readings(staff, bar, bar == 0 ? staff.Carried ?? 0 : found[index].At(bar), space))];
            for (int index = 0; index < staves.Count; index++)
            {
                List<Reading>[] others = [.. readings.Where((_, other) => other != index)];
                // Another staff that opens the system in a key it did not have tells of a change: the key brought here is over.
                bool changed = staves.Where((_, other) => other != index && readings[other] is [{ Fifths: { } fifths }] && fifths != staves[other].Carried).Any();
                Reading? carried = bar > 0 || changed || staves[index].Carried is null or 0 ? null : readings[index].Find(reading => reading.Fifths == staves[index].Carried);
                (Reading read, bool sure) = Choose(staves[index], bar, readings[index], carried ?? Agreed(readings[index], others), space);
                found[index].Add(bar, read);
                if (!sure)
                {
                    found[index].Guesses.Add((bar, readings[index][0].Glyphs[0].X));
                }
            }
        }

        return found;
    }

    /// <summary>The notehead an accidental may stand before: the nearest at its height, a few spaces on at most.</summary>
    public static PlacedGlyph? NoteOf(PlacedGlyph accidental, IEnumerable<PlacedGlyph> heads, double space) =>
        heads.Where(head => Math.Abs(head.Y - accidental.Y) < 0.3 * space && head.X - accidental.Right > -0.3 * space && head.X - accidental.Right < 5 * space)
            .OrderBy(head => head.X - accidental.Right).FirstOrDefault();

    /// <summary>Whether a natural stands close before a sharp or a flat at its height, as older engraving goes back from a double sharp to a sharp.</summary>
    public static bool OnlyCancels(PlacedGlyph sign, IEnumerable<PlacedGlyph> accidentals, double space) =>
        sign.Glyph == MusicGlyph.AccidentalNatural && accidentals.Any(next => next.Glyph is MusicGlyph.AccidentalSharp or MusicGlyph.AccidentalFlat
            && Math.Abs(next.Y - sign.Y) < 0.3 * space && Math.Abs(next.X - sign.Right) < 0.5 * space);

    private void Add(int bar, Reading read)
    {
        if (read.Fifths is not null || bar == 0)
        {
            Starts.Add((bar, read.Fifths ?? 0));
            Glyphs.UnionWith(read.Glyphs);
        }
    }

    /// <summary>
    /// What the signs at a bar's start may be, the most signs first: each last one with a note at its height after it may be
    /// that note's. Naturals alone are a key only when they cancel the whole one before.
    /// </summary>
    private static List<Reading> Readings(KeyStaff staff, int bar, int before, double space)
    {
        if (staff.Signs[bar] is not { } signs)
        {
            return [Reading.None];
        }

        bool cancels = signs.Naturals.Count > 0 && signs.Naturals.Count == Math.Abs(before);
        bool MayBeNotes(PlacedGlyph sign) => NoteOf(sign, staff.Heads, space) is not null;
        var readings = new List<Reading>();
        int count = signs.Signs.Count;
        while (count > 0)
        {
            readings.Add(new Reading(signs.Direction * count, [.. signs.Naturals, .. signs.Signs.Take(count)]));
            if (!MayBeNotes(signs.Signs[count - 1]))
            {
                return readings;
            }

            count--;
        }

        if (cancels)
        {
            readings.Add(new Reading(0, signs.Naturals));
        }

        if (!cancels || signs.Naturals.TrueForAll(MayBeNotes))
        {
            readings.Add(Reading.None);
        }

        return readings;
    }

    /// <summary>What another staff may be read as too, where one of the two can be read only so; null for nothing.</summary>
    private static Reading? Agreed(List<Reading> readings, List<Reading>[] others) =>
        readings.Find(reading => others.Any(other => (other.Count == 1 || readings.Count == 1) && other.Exists(its => its.Fifths == reading.Fifths)));

    /// <summary>What the signs are, and whether that is sure.</summary>
    /// <param name="known">What the system before or another staff says they are, null for nothing.</param>
    private static (Reading Read, bool Sure) Choose(KeyStaff staff, int bar, List<Reading> readings, Reading? known, double space)
    {
        Reading all = readings[0];
        if (all.Fifths is null)
        {
            return (all, true);
        }

        PlacedGlyph last = all.Glyphs[^1];
        PlacedGlyph? next = staff.Heads.Concat(staff.Accidentals).Where(glyph => glyph.X > last.X).MinBy(glyph => glyph.X);
        double gap = next is null ? double.MaxValue : (next.X - last.Right) / space;
        if (gap >= 1.5)
        {
            // Only a key stands this clear of the notes, whatever another part's is.
            return (all, true);
        }

        // With no note at its height the last sign is no note's, unless it is off the key's place too.
        KeySigns signs = staff.Signs[bar]!;
        return known is not null ? (known, true)
            : readings.Count == 1 ? (all, gap >= 1 || signs.InPlace == signs.Signs.Count)
            : gap < 0.5 && next!.Glyph.IsAccidental() ? BeforeChord(readings, space)
            : (IsNotes(signs, inside: bar > 0, gap) ? readings[1] : all, false);
    }

    /// <summary>Whether the last sign is likelier a note's: a step off the key's place, or alone inside a system close before the notes.</summary>
    private static bool IsNotes(KeySigns signs, bool inside, double gap) =>
        signs.InPlace < signs.Signs.Count || (inside && signs.Naturals.Count + signs.Signs.Count == 1 && gap < 1);

    /// <summary>
    /// The key before the accidentals of a chord, which stand closer to one another than to a key: all the last signs that
    /// close are the chord's.
    /// </summary>
    private static (Reading Read, bool Sure) BeforeChord(List<Reading> readings, double space)
    {
        List<PlacedGlyph> glyphs = readings[0].Glyphs;
        int kept = glyphs.Count - 1;
        while (kept > 0 && glyphs[kept].X - glyphs[kept - 1].Right < 0.5 * space)
        {
            kept--;
        }

        return readings.Find(reading => reading.Glyphs.Count == kept) is { } key ? (key, true) : (readings[^1], false);
    }
}