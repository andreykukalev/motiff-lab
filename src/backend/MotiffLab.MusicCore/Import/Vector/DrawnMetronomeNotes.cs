namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// The notes of metronome marks drawn as music is, a notehead with its stem, flag and dots, as LilyPond draws "♩ = 108"
/// (#1407). Such a note is no music: it is taken out of the page's music and put among its text, where
/// <see cref="PrintedTempos"/> reads the mark as it reads one whose note is a character.
/// </summary>
internal static class DrawnMetronomeNotes
{
    /// <summary>
    /// Moves each such note of a page from its music to its text: one off the staves, with no ledger line, right before "="
    /// and a number on its line of text. Changes the page.
    /// </summary>
    public static void MoveToText(VectorPage page, IReadOnlyList<VectorStaff> staves)
    {
        List<PlacedLetter> signs = PrintedTempos.Signs(page);
        foreach (PlacedLetter equals in page.Text.Where(static letter => letter.Value == '=').ToList())
        {
            if (Before(equals, page, staves) is not { } note || note.Letters(equals) is not { Count: > 0 } letters)
            {
                continue;
            }

            // The dots stand on the note's line, which may be a little over the words'.
            if (PrintedTempos.Read(letters[0], [.. signs.Where(sign => sign.X < note.Head.X || sign.X >= equals.X), .. letters]) is not null)
            {
                page.Glyphs.RemoveAll(glyph => glyph == note.Head || glyph == note.Flag || note.Dots.Contains(glyph));
                if (note.Stem is { } stem)
                {
                    page.Vertical.Remove(stem);
                }

                page.Text.AddRange(letters);
            }
        }
    }

    private sealed record DrawnNote(PlacedGlyph Head, Stroke? Stem, PlacedGlyph? Flag, List<PlacedGlyph> Dots)
    {
        /// <summary>The note and its dots as signs on the line of the words after it; none for a note no mark has.</summary>
        public List<PlacedLetter> Letters(PlacedLetter equals) => MetronomeNotes.Of(Head.Glyph, Flag?.Glyph.FlagCount() ?? 0) is { } sign
            ? [new PlacedLetter(sign, Head.X, equals.Y, equals.Size, Head.Right), .. Dots.Select(dot => new PlacedLetter(MetronomeNotes.Dot, dot.X, equals.Y, equals.Size, dot.Right))]
            : [];
    }

    /// <summary>The note drawn right before an "=", off the staves; null for none.</summary>
    private static DrawnNote? Before(PlacedLetter equals, VectorPage page, IReadOnlyList<VectorStaff> staves)
    {
        if (HeadBefore(equals, page) is not { } head || IsMusic(head, page, staves))
        {
            return null;
        }

        List<PlacedGlyph> dots = [.. page.Glyphs.Where(glyph => glyph.Glyph == MusicGlyph.AugmentationDot && glyph.X > head.X && IsOnLine(glyph, equals))];
        if (head.Glyph == MusicGlyph.NoteheadWhole)
        {
            return new DrawnNote(head, null, null, dots);
        }

        double width = head.Right - head.X;
        Stroke stem = page.Vertical.Find(line => Math.Abs(line.X0 - head.Right) < 0.2 * width && Math.Abs(line.Y1 - head.Y) < 0.5 * width && line.Length > width);
        return stem == default ? null
            : new DrawnNote(head, stem, page.Glyphs.Find(glyph => glyph.Glyph.IsFlag() && Math.Abs(glyph.X - stem.X0) < 0.3 * width && Math.Abs(glyph.Y - stem.Y0) < width), dots);
    }

    /// <summary>The nearest notehead before an "=" on its line, with no letter between them.</summary>
    private static PlacedGlyph? HeadBefore(PlacedLetter equals, VectorPage page) =>
        page.Glyphs.Where(glyph => glyph.Glyph.IsNotehead() && IsOnLine(glyph, equals)).MaxBy(static glyph => glyph.X) is { } head
        && equals.X - head.Right < 1.5 * equals.Size
        && !page.Text.Exists(letter => letter.X > head.X && letter.X < equals.X && Math.Abs(letter.Y - equals.Y) < 0.5 * equals.Size) ? head : null;

    /// <summary>Whether a sign of the music stands before an "=", on the line of the words or a little over it.</summary>
    private static bool IsOnLine(PlacedGlyph glyph, PlacedLetter equals) =>
        glyph.X < equals.X && equals.Y - glyph.Y > -0.15 * equals.Size && equals.Y - glyph.Y < 0.4 * equals.Size;

    /// <summary>Whether a head stands on a staff or on a ledger line of one, or hangs from it.</summary>
    private static bool IsMusic(PlacedGlyph head, VectorPage page, IReadOnlyList<VectorStaff> staves)
    {
        double width = head.Right - head.X;
        return staves.Any(staff => head.Y > staff.Top - (0.75 * staff.Space) && head.Y < staff.Bottom + (0.75 * staff.Space) && head.Right > staff.Left && head.X < staff.Right)
            // A ledger line is cut short between two close notes.
            || page.Horizontal.Exists(line => line.X0 < head.Right - (0.3 * width) && line.X1 > head.X + (0.3 * width) && line.Length < 3 * width && Math.Abs(line.Y0 - head.Y) < width);
    }
}