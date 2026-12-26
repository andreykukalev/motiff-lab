namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// A number printed in a text font where a tuplet's number may be: its value, left and right edges, baseline, size and font;
/// or, drawn as a glyph of a music font, an octave line's.
/// </summary>
internal sealed record PlacedNumber(int Value, double X, double Right, double Y, double Size, string Font = "", bool OctaveSign = false)
{
    /// <summary>The middle of the figure, about a third of the size above the baseline.</summary>
    public double Middle => Y - (0.35 * Size);

    /// <summary>The numbers digits print, those side by side made one ("1" and "3" make 13).</summary>
    public static IReadOnlyList<PlacedNumber> Joined(IEnumerable<PlacedNumber> digits)
    {
        var figures = new List<PlacedNumber>();
        foreach (PlacedNumber digit in digits.OrderBy(number => number.X))
        {
            int before = figures.FindIndex(figure => Math.Abs(figure.Y - digit.Y) < 0.1 * digit.Size
                && digit.X - figure.Right > -0.05 * digit.Size && digit.X - figure.Right < 0.2 * digit.Size);
            if (before >= 0)
            {
                figures[before] = figures[before] with { Value = (figures[before].Value * 10) + digit.Value, Right = digit.Right };
            }
            else
            {
                figures.Add(digit);
            }
        }

        return figures;
    }
}

/// <summary>A letter or sign, no digit, printed in a text font: its left edge, baseline and size; or a metronome mark's note (<see cref="MetronomeNotes"/>).</summary>
/// <param name="Right">Its right edge, where the next letter of its word begins.</param>
internal readonly record struct PlacedLetter(char Value, double X, double Y, double Size = 0, double Right = 0);