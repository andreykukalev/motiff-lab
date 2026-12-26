using System.Globalization;
using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>A metronome mark as printed.</summary>
/// <param name="X">Where the words it is part of begin ("Andante" of "Andante, a quarter = 72"): over the note it holds from.</param>
/// <param name="Unit">Its note, as MusicXML names it.</param>
/// <param name="Dots">The dots of its note.</param>
/// <param name="PerMinute">Its number as printed: "92", "c. 60–66".</param>
/// <param name="QuartersPerMinute">The tempo it plays at: the first number, in quarters.</param>
internal sealed record PrintedTempo(double X, string Unit, int Dots, string PerMinute, decimal QuartersPerMinute);

/// <summary>Finds the metronome marks printed over a system: a small note, "=" and a number on one line of text.</summary>
internal static partial class PrintedTempos
{
    /// <summary>The slowest and the fastest number a mark has: another is no tempo.</summary>
    private const int Slowest = 20, Fastest = 400;

    /// <summary>The marks over the system's top staff, no other staff of the page between.</summary>
    public static IEnumerable<PrintedTempo> Over(VectorPage page, VectorSystem system, IReadOnlyList<VectorStaff> pageStaves)
    {
        double top = system.Staves[0].Top;
        List<PlacedLetter> signs = Signs(page);
        foreach (PlacedLetter note in page.Text.Where(letter => MetronomeNotes.Unit(letter.Value) is not null && letter.Y < top
            && letter.X >= system.Left - (4 * system.Space) && letter.X <= system.Right && !pageStaves.Any(staff => staff.Top > letter.Y && staff.Top < top)))
        {
            if (Read(note, signs) is { } tempo)
            {
                yield return tempo;
            }
        }
    }

    /// <summary>The signs a mark may be printed with: the page's letters and digits, and the dots of its music fonts.</summary>
    public static List<PlacedLetter> Signs(VectorPage page) => [.. page.Text,
        .. page.Numbers.Where(static number => !number.OctaveSign).Select(static number => new PlacedLetter((char)('0' + number.Value), number.X, number.Y, number.Size, number.Right)),
        // A music font prints the dot of the mark's note as it prints every other.
        .. page.Glyphs.Where(static glyph => glyph.Glyph == MusicGlyph.AugmentationDot).Select(static dot => new PlacedLetter(MetronomeNotes.Dot, dot.X, dot.Y, dot.Size, dot.Right))];

    /// <summary>The mark a note begins among the signs of its page; null where no "=" and number follow it.</summary>
    public static PrintedTempo? Read(PlacedLetter note, List<PlacedLetter> signs)
    {
        // A music font's note may stand a little off the line of the words.
        List<PlacedLetter> line = [.. signs.Where(sign => Math.Abs(sign.Y - note.Y) < 0.2 * note.Size).OrderBy(sign => sign.X)];
        int at = line.IndexOf(note);
        (int first, int last) = (at, at);
        while (last + 1 < line.Count && GoOn(line[last], line[last + 1]))
        {
            last++;
        }

        if ((at > 0 && IsOfWord(line[at - 1], note)) || Mark().Match(string.Concat(line[(at + 1)..(last + 1)].Select(static sign => sign.Value))) is not { Success: true } mark
            || !decimal.TryParse(mark.Groups["number"].Value, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out decimal perMinute) || perMinute is < Slowest or > Fastest)
        {
            return null;
        }

        while (first > 0 && GoOn(line[first - 1], line[first]))
        {
            first--;
        }

        (string name, decimal quarters) = MetronomeNotes.Unit(note.Value)!.Value;
        int dots = mark.Groups["dots"].Length;
        string about = mark.Groups["about"].Value;
        return new PrintedTempo(line[first].X, name, dots, (about.Length > 0 ? about + " " : "") + mark.Groups["number"].Value + mark.Groups["to"].Value,
            perMinute * quarters * (2 - (1m / (1 << dots))));
    }

    /// <summary>Whether a sign is the letter right before another of one word: a legacy text font prints words with the same letters as the notes ("note = 72").</summary>
    private static bool IsOfWord(PlacedLetter before, PlacedLetter letter) =>
        (char.IsLetter(before.Value) || MetronomeNotes.Unit(before.Value) is not null) && letter.X - before.Right < 0.15 * Math.Min(before.Size, letter.Size);

    /// <summary>Whether two signs of a line are of one text, a word space or two between them at most.</summary>
    private static bool GoOn(PlacedLetter one, PlacedLetter next) => next.X - one.X < 2 * Math.Max(one.Size, next.Size);

    /// <summary>What follows the note, its spaces left out: its dots, "=", "c." or "ca." perhaps, the number, and the one it may go up to.</summary>
    [GeneratedRegex(@"^(?<dots>[.\uECB7]{0,2})=(?<about>ca?\.?|≈|~)?(?<number>\d{2,3}(\.\d+)?)(?<to>[-\u2013\u2014]\d{2,3})?", RegexOptions.ExplicitCapture | RegexOptions.CultureInvariant)]
    private static partial Regex Mark();
}